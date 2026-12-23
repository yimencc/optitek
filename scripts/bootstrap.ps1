[CmdletBinding()]
param(
    [string]$PythonVersion = '3.13',
    [string]$EnvDir = (Join-Path $env:USERPROFILE 'envs\optitek-project')
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

. (Join-Path $PSScriptRoot 'use-env.ps1') -EnvDir $EnvDir
$env:UV_PYTHON = $PythonVersion

if (Test-Path -LiteralPath (Join-Path $root '.venv')) {
    Write-Warning "Found an in-repo .venv. This project uses the external env at $EnvDir; remove or ignore the in-repo .venv to avoid two environments."
}

& uv python install $PythonVersion
if ($LASTEXITCODE -ne 0) { throw "uv python install failed" }

$lock = Join-Path $root 'uv.lock'
if (Test-Path -LiteralPath $lock) {
    & uv sync --all-packages --locked
} else {
    & uv sync --all-packages
}
if ($LASTEXITCODE -ne 0) { throw "uv sync failed" }

& uv run python -V
if ($LASTEXITCODE -ne 0) { throw "python check failed" }

& uv run pytest
if ($LASTEXITCODE -ne 0) { throw "pytest failed" }
