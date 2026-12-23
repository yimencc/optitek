[CmdletBinding()]
param(
    [string]$OutDir = 'artifacts\dist',
    [string]$EnvDir = (Join-Path $env:USERPROFILE 'envs\optitek-project')
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

. (Join-Path $PSScriptRoot 'use-env.ps1') -EnvDir $EnvDir

if (-not (Test-Path -LiteralPath (Join-Path $root 'uv.lock'))) {
    throw "uv.lock does not exist yet. Run scripts\bootstrap.ps1 first (Phase 3)."
}

& uv sync --all-packages --locked
if ($LASTEXITCODE -ne 0) { throw "uv sync failed" }

& uv build --all-packages --no-build-isolation --out-dir $OutDir --clear
if ($LASTEXITCODE -ne 0) { throw "uv build failed" }

$constraints = Join-Path $OutDir 'constraints.txt'
& uv export --frozen --no-dev --no-emit-workspace --no-hashes --output-file $constraints
if ($LASTEXITCODE -ne 0) { throw "uv export failed" }

Write-Host "Artifacts:"
Get-ChildItem -LiteralPath $OutDir | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize
