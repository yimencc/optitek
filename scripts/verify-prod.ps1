[CmdletBinding()]
param(
    [string]$PythonVersion = '3.13',
    [string]$EnvDir = (Join-Path $env:USERPROFILE 'envs\optitek-prod-sim'),
    [string]$DevEnvDir = (Join-Path $env:USERPROFILE 'envs\optitek-project'),
    [string]$OutDir = 'artifacts\dist',
    [switch]$Recreate,
    [switch]$StaleCheck
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# ---- validate the production env path before any deletion -------------------
$userEnvRoot = (Join-Path $env:USERPROFILE 'envs').TrimEnd('\')
$runnerTemp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP.TrimEnd('\') } else { $null }
$envPath = [System.IO.Path]::GetFullPath($EnvDir).TrimEnd('\')
$rootPath = [System.IO.Path]::GetFullPath($root).TrimEnd('\')
$isUserEnv = $envPath.StartsWith($userEnvRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)
$isRunnerEnv = $runnerTemp -and $envPath.StartsWith($runnerTemp + '\', [System.StringComparison]::OrdinalIgnoreCase)
if (-not ($isUserEnv -or $isRunnerEnv)) {
    throw "Refusing EnvDir outside allowed roots: $envPath (allowed: $userEnvRoot\*, RUNNER_TEMP\*)"
}
if ($envPath -eq $rootPath -or $envPath -eq $env:USERPROFILE.TrimEnd('\')) {
    throw "Refusing to use a broad path as EnvDir: $envPath"
}

$outPath = if ([System.IO.Path]::IsPathRooted($OutDir)) { $OutDir } else { Join-Path $root $OutDir }
$neutral = Join-Path $root 'artifacts'
New-Item -ItemType Directory -Path $neutral -Force | Out-Null

# ---- build wheels from the dev env, using the committed lock ---------------
if (-not (Test-Path -LiteralPath (Join-Path $root 'uv.lock'))) {
    throw "uv.lock is missing. Run scripts\bootstrap.ps1 first (Phase 3)."
}

Write-Host "== Building wheels using dev env: $DevEnvDir =="
& (Join-Path $PSScriptRoot 'build-wheels.ps1') -OutDir $OutDir -EnvDir $DevEnvDir

$optitekWhl = Get-ChildItem -LiteralPath $outPath -Filter 'optitek-0.2.0-*.whl' -File | Select-Object -First 1
$prodsimuWhl = Get-ChildItem -LiteralPath $outPath -Filter 'prodsimu-0.1.0-*.whl' -File | Select-Object -First 1
$constraints = Join-Path $outPath 'constraints.txt'
foreach ($p in @($optitekWhl, $prodsimuWhl, (Get-Item -LiteralPath $constraints -ErrorAction SilentlyContinue))) {
    if ($null -eq $p) { throw "Required build artifact missing under $outPath" }
}

# ---- clean production-simulation venv --------------------------------------
if (Test-Path -LiteralPath $envPath) {
    if (-not $Recreate) {
        throw "Production env already exists: $envPath. Pass -Recreate to rebuild it, or choose another -EnvDir."
    }
    Remove-Item -LiteralPath $envPath -Recurse -Force
}

Write-Host "== Creating clean production env: $envPath =="
& uv venv --python $PythonVersion $envPath
if ($LASTEXITCODE -ne 0) { throw "uv venv failed" }
$prodPy = Join-Path $envPath 'Scripts\python.exe'

Write-Host "== Installing local wheels + lock-derived constraints =="
& uv pip install --python $prodPy `
    --constraint $constraints `
    $optitekWhl.FullName `
    $prodsimuWhl.FullName
if ($LASTEXITCODE -ne 0) { throw "Production wheel install failed" }

# Run from a neutral directory so the source tree cannot shadow site-packages.
Push-Location $neutral
try {
    Write-Host "== Verifying wheel install (source tree not on sys.path) =="
    & $prodPy -m prodsimu --verify-install
    if ($LASTEXITCODE -ne 0) { throw "Production install verification failed" }

    Write-Host "== Resolved paths / dependency versions =="
    & $prodPy -c "import optitek, optitek.io, prodsimu, numpy, scipy, skimage; print('optitek', optitek.__version__, optitek.__file__); print('io', optitek.io.__file__); print('prodsimu', prodsimu.__version__, prodsimu.__file__); print('numpy', numpy.__version__, 'scipy', scipy.__version__, 'skimage', skimage.__version__)"
    if ($LASTEXITCODE -ne 0) { throw "Version/path probe failed" }

    if ($StaleCheck) {
        Write-Host "== Stale check: old optitek 0.1.0 must be rejected =="
        $staleRoot = Join-Path $root 'artifacts\stale'
        $staleDist = Join-Path $staleRoot 'dist'
        $staleVenv = Join-Path $staleRoot 'venv'
        if (Test-Path -LiteralPath $staleRoot) { Remove-Item -LiteralPath $staleRoot -Recurse -Force }
        New-Item -ItemType Directory -Path $staleRoot -Force | Out-Null

        $fixture = Join-Path $root 'optitek-sim\tests\fixtures\stale_optitek'
        $devPy = Join-Path $DevEnvDir 'Scripts\python.exe'
        & uv build $fixture --no-build-isolation --python $devPy --out-dir $staleDist --clear
        if ($LASTEXITCODE -ne 0) { throw "Building stale fixture wheel failed" }
        $fixtureWhl = Get-ChildItem -LiteralPath $staleDist -Filter 'optitek-0.1.0-*.whl' -File | Select-Object -First 1
        if ($null -eq $fixtureWhl) { throw "Stale fixture wheel missing under $staleDist" }

        & uv venv --python $PythonVersion $staleVenv
        if ($LASTEXITCODE -ne 0) { throw "Stale-check venv creation failed" }
        $stalePy = Join-Path $staleVenv 'Scripts\python.exe'
        & uv pip install --python $stalePy --no-deps $fixtureWhl.FullName $prodsimuWhl.FullName
        if ($LASTEXITCODE -ne 0) { throw "Installing stale fixture/prodsimu failed" }

        $staleLog = Join-Path $neutral 'stale-check.log'
        & $stalePy -m prodsimu --verify-install *> $staleLog
        $staleExit = $LASTEXITCODE
        $staleText = Get-Content -LiteralPath $staleLog -Raw -ErrorAction SilentlyContinue
        if ($staleExit -eq 0) {
            throw "Stale check FAILED: old optitek 0.1.0 was accepted. Log: $staleLog"
        }
        if ($staleText -notmatch 'INSTALL VERIFICATION FAILED') {
            throw "Stale check did not fail with the expected verification error. Log: $staleLog"
        }
        if ($staleText -notmatch 'missing expected API|no __version__') {
            throw "Stale check failed for an unexpected reason. Log: $staleLog"
        }
        Write-Host "Stale check OK: old optitek 0.1.0 rejected (log: $staleLog)"
    }
}
finally {
    Pop-Location
}

Write-Host "PRODUCTION VERIFICATION OK: $envPath"
exit 0
