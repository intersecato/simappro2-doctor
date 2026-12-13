<#
.SYNOPSIS
    SimAppPro 2 Doctor - Modular patcher for SimAppPro 2 (WINCTRL / WinWing).
.DESCRIPTION
    Discovers patch modules in ./patches/*.ps1 and checks, applies, or restores them
    with automatic SHA-256 backups and safe atomic writes.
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

function Get-ShortHash {
    param([string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.Substring(0, 16).ToLower()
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

$patches = @(Get-LoadedPatches)

if ($Action -eq 'list') {
    Write-Output "Available patches ($($patches.Count)):"
    foreach ($p in $patches) {
        Write-Output ("  - {0,-24} | {1} | Upstream fixed: {2}" -f $p.Id, $p.Name, $p.FixedUpstream)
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

foreach ($p in $patches) {
    Write-Output ""
    Write-Output "=== [$($p.Id)] $($p.Name) ==="
    Write-Output "Target: $($p.TargetPath)"

    $patchBackupDir = Join-Path $BackupDir $p.Id

    if ($Action -eq 'restore') {
        $fileName = Split-Path $p.TargetPath -Leaf
        $baks = Get-ChildItem -LiteralPath $patchBackupDir -Filter "$fileName.original-*" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime
        if (-not $baks) {
            Write-Output "Status: no backup found to restore."
            continue
        }
        $latest = $baks[-1].FullName
        Copy-Item -LiteralPath $latest -Destination $p.TargetPath -Force
        Write-DoctorLog "[$($p.Id)] restored from $(Split-Path $latest -Leaf)"
        Write-Output "Status: RESTORED from $latest"
        continue
    }

    if (-not (Test-Path -LiteralPath $p.TargetPath)) {
        Write-Output "Status: target file not found (is SimAppPro 2 installed and started at least once?)."
        $exitCode = 1
        continue
    }

    $text = [IO.File]::ReadAllText($p.TargetPath, $Utf8NoBom)
    $hash = Get-ShortHash -Path $p.TargetPath
    $stateInfo = & $p.GetState $text
    $state = if ($stateInfo -is [hashtable]) { $stateInfo.State } else { $stateInfo }
    $detail = if ($stateInfo -is [hashtable] -and $stateInfo.Detail) { " ($($stateInfo.Detail))" } else { "" }

    Write-Output "State:  $state$detail | sha256: $hash"

    if ($Action -eq 'check') {
        continue
    }

    if ($Action -eq 'apply') {
        switch ($state) {
            'patched' {
                Write-Output "Result: Already patched, nothing to do."
            }
            'applicable' {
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

Write-Output ""
exit $exitCode
