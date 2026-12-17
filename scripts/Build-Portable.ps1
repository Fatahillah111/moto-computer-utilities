#requires -Version 5.1
<#
.SYNOPSIS
    Packages MOTO Computer Utilities as a folder that can be copied to a USB drive.
.EXAMPLE
    .\scripts\Build-Portable.ps1 -Destination E:\
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $Destination,

    [string] $FolderName = 'MOTO Computer Utilities'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$destinationRoot = [System.IO.Path]::GetFullPath($Destination)
$packagePath = Join-Path $destinationRoot $FolderName
$entryPoint = Join-Path $repoRoot 'MOTO-Computer-Utilities.ps1'

if (-not (Test-Path -LiteralPath $entryPoint -PathType Leaf)) {
    throw "The application entry point was not found: $entryPoint"
}
if (-not (Test-Path -LiteralPath $destinationRoot -PathType Container)) {
    throw "Destination does not exist: $destinationRoot"
}
if (-not (Test-Path -LiteralPath $packagePath)) {
    New-Item -Path $packagePath -ItemType Directory | Out-Null
}

Copy-Item -LiteralPath $entryPoint -Destination $packagePath -Force

foreach ($name in @('README.md', 'LICENSE', 'Config-Default.ini', 'Run-MOTO.cmd')) {
    $source = Join-Path $repoRoot $name
    if (Test-Path -LiteralPath $source -PathType Leaf) {
        Copy-Item -LiteralPath $source -Destination $packagePath -Force
    }
}

$configSource = Join-Path $repoRoot 'config'
if (Test-Path -LiteralPath $configSource -PathType Container) {
    Copy-Item -LiteralPath $configSource -Destination $packagePath -Recurse -Force
}

Write-Host "Portable package is ready: $packagePath" -ForegroundColor Green
Write-Host 'Run MOTO-Computer-Utilities.ps1 from the USB drive. Winget requires internet access and may not be available on every Windows installation.' -ForegroundColor Cyan
