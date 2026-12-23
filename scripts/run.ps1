[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$UvArgs
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

. (Join-Path $PSScriptRoot 'use-env.ps1')

Push-Location $root
try {
    & uv run @UvArgs
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
