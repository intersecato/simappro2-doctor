<#
.SYNOPSIS
    Builds SimAppPro2-Doctor.exe using the built-in Windows .NET Framework C# compiler (csc.exe).
#>
[CmdletBinding()]
param(
    [string]$Output = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Output)) {
    $Output = Join-Path $PSScriptRoot 'SimAppPro2-Doctor.exe'
}

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) {
    $csc = 'C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $csc)) {
    throw 'Built-in C# compiler (csc.exe) not found.'
}

$src = Join-Path $PSScriptRoot 'src\DoctorLauncher.cs'
if (-not (Test-Path -LiteralPath $src)) {
    throw "Source file not found: $src"
}

$cscArgs = @(
    '/nologo',
    '/optimize+',
    '/target:exe',
    "/out:$Output"
)

# Embed doctor.ps1, lib/*.ps1, and patches/*.ps1 so the exe can run standalone
$embedFiles = @(
    @{ Path = (Join-Path $PSScriptRoot 'doctor.ps1'); Name = 'embedded/doctor.ps1' },
    @{ Path = (Join-Path $PSScriptRoot 'lib\Asar.ps1'); Name = 'embedded/lib/Asar.ps1' }
)
$patchFiles = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'patches') -Filter '*.ps1' | Sort-Object Name
foreach ($pf in $patchFiles) {
    $embedFiles += @{ Path = $pf.FullName; Name = "embedded/patches/$($pf.Name)" }
}

foreach ($ef in $embedFiles) {
    if (-not (Test-Path -LiteralPath $ef.Path)) {
        throw "Required embedded file not found: $($ef.Path)"
    }
    $cscArgs += "/resource:$($ef.Path),$($ef.Name)"
}

$cscArgs += $src

& $csc @cscArgs
if ($LASTEXITCODE -ne 0) {
    throw "Build failed with exit code $LASTEXITCODE"
}

Write-Output "Built: $Output (embedded $($embedFiles.Count) files)"
