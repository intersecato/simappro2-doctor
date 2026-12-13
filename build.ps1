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

& $csc /nologo /optimize+ /target:exe /out:$Output $src
if ($LASTEXITCODE -ne 0) {
    throw "Build failed with exit code $LASTEXITCODE"
}

Write-Output "Built: $Output"
