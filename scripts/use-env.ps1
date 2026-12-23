[CmdletBinding()]
param(
    [string]$EnvDir = (Join-Path $env:USERPROFILE 'envs\optitek-project')
)

$env:UV_PROJECT_ENVIRONMENT = $EnvDir
Write-Host "UV_PROJECT_ENVIRONMENT=$EnvDir"
