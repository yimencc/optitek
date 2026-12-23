# Environments

## Status

Phase 3 is complete: the external Python 3.13 environments have been created and verified:

- dev: `C:\Users\chenc\envs\optitek-project` (Python 3.13.18, 14 tests passed)
- production simulation: `C:\Users\chenc\envs\optitek-prod-sim` (wheel install verified; old 0.1.0 rejected by stale check)

The old conda `optitek` environment, `.venv_prod`, broken `optitek\venv`, and the old source directories were retired in Phase 4; see "Retired environments" below.

## Target baseline

| Item | Value |
|---|---|
| Python | **3.13** (`requires-python = ">=3.12,<3.14"`) |
| Package manager / workspace | uv 0.13.9 (or compatible) |
| Dev environment | `C:\Users\chenc\envs\optitek-project` |
| Production simulation environment | `C:\Users\chenc\envs\optitek-prod-sim` |
| Workspace lockfile | `uv.lock` (generated and committed in Phase 3) |
| Source of Python 3.13 | uv-managed CPython (`uv python install 3.13`) |

Why not the current defaults?

- System `python` on PATH is 3.14.10; the pinned numpy/scipy/scikit-image stack is only declared/validated through Python 3.13.
- Python 3.10 reached end-of-life on 2026-10-01; the old conda `optitek` env (3.10.22) is not a new-production baseline.
- `conda` is not on PATH (and `auto_activate_base` is false); relying on conda activation is fragile.

## Dev and production environments

| | Dev | Production simulation |
|---|---|---|
| Purpose | edit code, tests, IDE | verify the built/installed artifacts |
| Contents | workspace packages editable + dev tools | built `optitek` and `prodsimu` wheels + runtime dependencies |
| Location | `C:\Users\chenc\envs\optitek-project` | `C:\Users\chenc\envs\optitek-prod-sim` |
| Interpreter | uv-managed CPython 3.13 | clean venv from uv-managed CPython 3.13 |
| Sees source? | yes (editable) | no; imports must resolve under the venv's `site-packages` |

Environments are intentionally **outside** `H:\Huawei Drive\`; the repository only contains code, lockfile, docs, and scripts.

## uv environment override (important)

`UV_PROJECT_ENVIRONMENT` is process-scoped. Running bare `uv run` in a new shell without setting it would create a `.venv` inside the repository, different from the external environment used by the IDE.

Use the wrappers:

```powershell
# Set for the current shell (dot-source)
. .\scripts\use-env.ps1

# Or run through the wrapper
.\scripts\run.ps1 pytest -q
```

`scripts\bootstrap.ps1` sets the environment variable for its own process, syncs the workspace, and runs tests. `scripts\use-env.ps1` defaults to `%USERPROFILE%\envs\optitek-project` and accepts `-EnvDir`.

## Commands (Phase 3)

```powershell
# First-time dev environment + workspace sync + tests
.\scripts\bootstrap.ps1

# Build wheels and export lock-derived constraints
.\scripts\build-wheels.ps1
```

The production verification script (`scripts\verify-prod.ps1`) now exists. It:

1. install the two local wheels with `--constraint artifacts\dist\constraints.txt`;
2. run `prodsimu --verify-install`;
3. verify `optitek.__file__` is under the prod venv `site-packages`;
4. run the stale-install negative check (`-StaleCheck`).

Usage:

```powershell
.\scripts\verify-prod.ps1 -Recreate -StaleCheck
```

The Phase 3 run installed `optitek 0.2.0`, `prodsimu 0.1.0`, numpy 2.2.6, scipy 1.15.3, scikit-image 0.25.2 (matching the lock), and rejected the old 0.1.0 fixture with `INSTALL VERIFICATION FAILED`.

## Retired environments (Phase 4)

| Object | Final status |
|---|---|
| conda env `optitek` (3.10.22, editable) | **removed**. `conda env remove` was blocked by channel Terms-of-Service prompts; the environment directory was removed directly without accepting any ToS; conda now lists only base + `optics`. |
| `ProdSimuForOptitek\.venv_prod` (3.10.20, old GitHub 0.1.0) | **deleted** |
| `optitek\venv` (incomplete, no interpreter) | **deleted** |
| old `003-Workspace\optitek` and `ProdSimuForOptitek` source dirs | **moved** to `H:\Huawei Drive\004-Archives\optitek-pre-monorepo-20261216-143458\` |
| `envs\-p` empty stray dir | **deleted** |
| conda env `optics` (3.10.20) | **kept**; don't install project pins into it |
| system Python 3.14.10 / conda base / uv 3.14.10 | **kept**; unrelated usage; never use for this project |
| `003-Workspace\site-packages` | **kept unchanged**; legacy code folder, not an environment; don't add to `PYTHONPATH` |

The Phase 0 backup and history bundle remain at `C:\Users\chenc\Backups\optitek-pre-monorepo-20261216-143458\`.

## Known permissions/operational notes

- Huawei Drive sync can leave stale files/permissions (e.g. `.git/COMMIT_EDITMSG` once blocked a commit until removed). Git operations should be done when sync is idle; backups are kept on local C:.
- Keep `uv.lock` committed; production dependencies must be constrained from the lock (`uv export --frozen --no-dev --no-emit-workspace --no-hashes`).
- The old `.venv_prod` depends on `envs\optics` via `pyvenv.cfg`; it is not a self-contained production environment.
- **Editable-dev namespace note (resolved)**: the library subproject directory is now `optitek-lib/` (package name remains `optitek`), so the repository root no longer contains an `optitek/` directory that can shadow the editable package. `python -c "import optitek"` and `python -m prodsimu` from the root now resolve the installed packages. Production verification still runs from `artifacts/` as a neutral directory.
