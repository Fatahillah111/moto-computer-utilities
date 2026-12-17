<#
    moto-release.ps1 - Tag and publish a GitHub release for MOTO Computer Utilities.

    Requires the GitHub CLI: https://cli.github.com/  (run "gh auth login" once)

    Examples:
        .\scripts\moto-release.ps1 -Tag v1.0.1
        .\scripts\moto-release.ps1 -Tag v1.0.1 -Owner Fatahillah111 -Repo moto-computer-utilities
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,

    [string]$Owner = 'Fatahillah111',
    [string]$Repo = 'moto-computer-utilities',
    [string]$Notes = ''
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'GitHub CLI (gh) is required. Install it from https://cli.github.com/ and run "gh auth login".'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$script   = Join-Path $repoRoot 'MOTO-Computer-Utilities.ps1'
if (-not (Test-Path $script)) {
    throw "MOTO-Computer-Utilities.ps1 not found at $script"
}

if ([string]::IsNullOrWhiteSpace($Notes)) {
    $Notes = "MOTO Computer Utilities $Tag release. See README.md for usage."
}

# Create the tag on the current commit and a release with the script attached.
git -C $repoRoot tag $Tag
if ($LASTEXITCODE -ne 0) { throw "git tag $Tag failed (already exists?)" }
git -C $repoRoot push origin $Tag
if ($LASTEXITCODE -ne 0) { throw "git push origin $Tag failed" }

gh release create $Tag --repo "$Owner/$Repo" --title "MOTO Computer Utilities $Tag" --notes $Notes "$script"
if ($LASTEXITCODE -ne 0) { throw 'gh release create failed' }

Write-Host "Release $Tag published: https://github.com/$Owner/$Repo/releases/tag/$Tag" -ForegroundColor Green
Write-Host "One-liner for users:"
Write-Host "irm https://raw.githubusercontent.com/$Owner/$Repo/main/MOTO-Computer-Utilities.ps1 | iex"
