<#
.SYNOPSIS
    SimAppPro 2 Doctor - Modular patcher for SimAppPro 2 (WINCTRL / WinWing).
.DESCRIPTION
    Discovers patch modules in ./patches/*.ps1 and checks, applies, or restores them
    with automatic SHA-256 backups and safe atomic writes (supports plain files and app.asar).
#>
[CmdletBinding()]
param(
    [ValidateSet('check', 'apply', 'restore', 'list')]
    [string]$Action = 'check',

    [string]$Patch = '',

    [string]$PatchesDir = '',

    [string]$BackupDir = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($PatchesDir)) { $PatchesDir = Join-Path $PSScriptRoot 'patches' }
if ([string]::IsNullOrWhiteSpace($BackupDir)) { $BackupDir = Join-Path $PSScriptRoot 'backup' }
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

. (Join-Path $PSScriptRoot 'lib\Asar.ps1')

function Get-ShortHash {
    param([string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($Path)
    try {
        $bytes = $sha.ComputeHash($fs)
        return ([BitConverter]::ToString($bytes) -replace '-', '').Substring(0, 16).ToLower()
    }
    finally {
        $fs.Close()
        $sha.Dispose()
    }
}

function Write-DoctorLog {
    param([string]$Message)
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $line = "{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath (Join-Path $BackupDir 'doctor.log') -Value $line -Encoding UTF8
}

function Get-LoadedPatches {
    if (-not (Test-Path -LiteralPath $PatchesDir)) {
        throw "Patches directory not found: $PatchesDir"
    }
    $files = Get-ChildItem -LiteralPath $PatchesDir -Filter '*.ps1' | Sort-Object Name
    $list = @()
    foreach ($f in $files) {
        $mod = & $f.FullName
        if ($null -eq $mod -or [string]::IsNullOrWhiteSpace($mod.Id)) {
            throw "Invalid patch module: $($f.Name)"
        }
        if ([string]::IsNullOrWhiteSpace($Patch) -or $mod.Id -eq $Patch) {
            $list += $mod
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($Patch) -and $list.Count -eq 0) {
        throw "Patch '$Patch' not found in $PatchesDir"
    }
    return $list
}

function Get-SimAppProProcesses {
    return @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match 'SimAppPro' })
}

function Get-PatchTargetType {
    param($Mod)
    if ($Mod.PSObject.Properties['TargetType'] -and $Mod.TargetType) {
        return $Mod.TargetType
    }
    return 'file'
}

$patches = @(Get-LoadedPatches)

if ($Action -eq 'list') {
    Write-Output "Available patches ($($patches.Count)):"
    foreach ($p in $patches) {
        $t = Get-PatchTargetType $p
        Write-Output ("  - {0,-28} | {1,-4} | {2} | Upstream: {3}" -f $p.Id, $t, $p.Name, $p.FixedUpstream)
    }
    exit 0
}

if ($Action -in @('apply', 'restore')) {
    $running = Get-SimAppProProcesses
    if ($running.Count -gt 0) {
        Write-Warning "SimAppPro appears to be running ($($running.ProcessName -join ', ')). Exit it from the tray icon before applying or restoring patches."
    }
}

$exitCode = 0
$asarCache = @{}           # AsarPath -> Archive
$asarPending = @{}         # AsarPath -> @{ EntryPath -> [byte[]] }
$asarAppliedIds = @{}      # AsarPath -> [string[]]
$restoredTargets = @{}     # TargetPath -> $true

foreach ($p in $patches) {
    $targetType = Get-PatchTargetType $p
    Write-Output ""
    Write-Output "=== [$($p.Id)] $($p.Name) ==="
    Write-Output "Target: $($p.TargetPath)"

    if ($Action -eq 'restore') {
        $backupSub = if ($targetType -eq 'asar') { 'app.asar' } else { $p.Id }
        if ($targetType -eq 'asar' -and $restoredTargets.ContainsKey($p.TargetPath)) {
            Write-Output "Status: already restored app.asar in this run."
            continue
        }
        $patchBackupDir = Join-Path $BackupDir $backupSub
        $fileName = Split-Path $p.TargetPath -Leaf
        $baks = Get-ChildItem -LiteralPath $patchBackupDir -Filter "$fileName.original-*" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime
        if (-not $baks) {
            Write-Output "Status: no backup found to restore."
            continue
        }
        $latest = $baks[-1].FullName
        Copy-Item -LiteralPath $latest -Destination $p.TargetPath -Force
        $restoredTargets[$p.TargetPath] = $true
        Write-DoctorLog "[$($p.Id)] restored from $(Split-Path $latest -Leaf)"
        Write-Output "Status: RESTORED from $latest"
        continue
    }

    if (-not (Test-Path -LiteralPath $p.TargetPath)) {
        Write-Output "Status: target file not found (is SimAppPro 2 installed and started at least once?)."
        $exitCode = 1
        continue
    }

    $hash = Get-ShortHash -Path $p.TargetPath

    if ($targetType -eq 'file') {
        $text = [IO.File]::ReadAllText($p.TargetPath, $Utf8NoBom)
        $stateInfo = & $p.GetState $text
        $state = if ($stateInfo -is [hashtable]) { $stateInfo.State } else { $stateInfo }
        $detail = if ($stateInfo -is [hashtable] -and $stateInfo.Detail) { " ($($stateInfo.Detail))" } else { "" }
        Write-Output "State:  $state$detail | sha256: $hash"

        if ($Action -eq 'check') { continue }

        if ($Action -eq 'apply') {
            switch ($state) {
                'patched' { Write-Output "Result: Already patched, nothing to do." }
                'applicable' {
                    $patchBackupDir = Join-Path $BackupDir $p.Id
                    New-Item -ItemType Directory -Force -Path $patchBackupDir | Out-Null
                    $fileName = Split-Path $p.TargetPath -Leaf
                    $bakPath = Join-Path $patchBackupDir "$fileName.original-$hash"
                    if (-not (Test-Path -LiteralPath $bakPath)) {
                        Copy-Item -LiteralPath $p.TargetPath -Destination $bakPath
                    }
                    $patchedText = & $p.Apply $text
                    if ([string]::IsNullOrEmpty($patchedText) -or $patchedText -eq $text) {
                        Write-Output "Result: Patch produced no changes, aborted."
                        $exitCode = 2
                        continue
                    }
                    $tmpPath = "$($p.TargetPath).doctor.tmp"
                    [IO.File]::WriteAllText($tmpPath, $patchedText, $Utf8NoBom)
                    Move-Item -LiteralPath $tmpPath -Destination $p.TargetPath -Force
                    $newHash = Get-ShortHash -Path $p.TargetPath
                    Write-DoctorLog "[$($p.Id)] applied $hash -> $newHash (backup $(Split-Path $bakPath -Leaf))"
                    Write-Output "Result: FIXED -> $newHash (backup: $bakPath)"
                }
                default {
                    Write-Output "Result: Unsupported version / pattern mismatch, NOT patching."
                    $exitCode = 2
                }
            }
        }
    }
    elseif ($targetType -eq 'asar') {
        if (-not $asarCache.ContainsKey($p.TargetPath)) {
            $asarCache[$p.TargetPath] = Read-AsarArchive -AsarPath $p.TargetPath
        }
        $archive = $asarCache[$p.TargetPath]

        $entryStates = @()
        $entryTexts = @{}
        foreach ($entry in $p.AsarEntries) {
            $eText = Read-AsarEntryText -Archive $archive -EntryPath $entry -Encoding $Utf8NoBom
            if ($null -eq $eText) {
                $entryStates += @{ Entry = $entry; State = 'unsupported'; Detail = 'entry missing' }
                continue
            }
            $entryTexts[$entry] = $eText
            $sInfo = & $p.GetState $eText $entry
            $s = if ($sInfo -is [hashtable]) { $sInfo.State } else { $sInfo }
            $d = if ($sInfo -is [hashtable] -and $sInfo.Detail) { $sInfo.Detail } else { '' }
            $entryStates += @{ Entry = $entry; State = $s; Detail = $d }
        }

        $overallState = if (($entryStates | Where-Object { $_.State -eq 'unsupported' }).Count -gt 0) {
            'unsupported'
        } elseif (($entryStates | Where-Object { $_.State -eq 'applicable' }).Count -gt 0) {
            'applicable'
        } else {
            'patched'
        }

        $detailSummary = ($entryStates | ForEach-Object { "$(Split-Path $_.Entry -Leaf): $($_.State)" }) -join ', '
        Write-Output "State:  $overallState ($detailSummary) | asar sha256: $hash"

        if ($Action -eq 'check') { continue }

        if ($Action -eq 'apply') {
            switch ($overallState) {
                'patched' { Write-Output "Result: Already patched, nothing to do." }
                'applicable' {
                    if (-not $asarPending.ContainsKey($p.TargetPath)) {
                        $asarPending[$p.TargetPath] = @{}
                        $asarAppliedIds[$p.TargetPath] = @()
                    }
                    foreach ($es in $entryStates) {
                        if ($es.State -ne 'applicable') { continue }
                        $orig = if ($asarPending[$p.TargetPath].ContainsKey($es.Entry)) {
                            $Utf8NoBom.GetString($asarPending[$p.TargetPath][$es.Entry])
                        } else {
                            $entryTexts[$es.Entry]
                        }
                        $patched = & $p.Apply $orig $es.Entry
                        if ([string]::IsNullOrEmpty($patched) -or $patched -eq $orig) {
                            Write-Output "Result: Patch produced no changes for $($es.Entry), aborted."
                            $exitCode = 2
                            continue
                        }
                        $asarPending[$p.TargetPath][$es.Entry] = $Utf8NoBom.GetBytes($patched)
                    }
                    $asarAppliedIds[$p.TargetPath] += $p.Id
                    Write-Output "Result: Queued for app.asar repack."
                }
                default {
                    Write-Output "Result: Unsupported version / pattern mismatch, NOT patching."
                    $exitCode = 2
                }
            }
        }
    }
}

if ($Action -eq 'apply' -and $asarPending.Count -gt 0) {
    foreach ($asarPath in $asarPending.Keys) {
        $repls = $asarPending[$asarPath]
        if ($repls.Count -eq 0) { continue }
        $hash = Get-ShortHash -Path $asarPath
        $asarBackupDir = Join-Path $BackupDir 'app.asar'
        New-Item -ItemType Directory -Force -Path $asarBackupDir | Out-Null
        $bakPath = Join-Path $asarBackupDir "app.asar.original-$hash"
        if (-not (Test-Path -LiteralPath $bakPath)) {
            Copy-Item -LiteralPath $asarPath -Destination $bakPath
        }
        Write-Output ""
        Write-Output "=== Repacking app.asar ($($repls.Count) entries) ==="
        Write-AsarWithReplacements -AsarPath $asarPath -Replacements $repls
        $newHash = Get-ShortHash -Path $asarPath
        $ids = $asarAppliedIds[$asarPath] -join ', '
        Write-DoctorLog "[app.asar: $ids] applied $hash -> $newHash (backup $(Split-Path $bakPath -Leaf))"
        Write-Output "Result: FIXED app.asar -> $newHash (backup: $bakPath)"
    }
}

Write-Output ""
exit $exitCode
