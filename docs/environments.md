# Environments

## Status

Phase 1 is complete and did **not** create or modify environments. The new Python 3.13 environment is created in Phase 3. The old conda `optitek` environment and the old `.venv_prod` remain untouched until production acceptance passes.

## Target baseline

| Item | Value |
|---|---|
| Python | **3.13** (`requires-python = ">=3.12,<3.14"`) |
| Package manager / workspace | uv 0.13.9 (or compatible) |
| Dev environment | `C:\Users\chenc\envs\optitek-project` |
| Production simulation environment | `C:\Users\chenc\envs\optitek-prod-sim` |
| Workspace lockfile | `uv.lock` (generated/committed in Phase 3) |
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

The production verification script (`scripts\verify-prod.ps1`) is added with the application in Phase 2/3. It must:

1. install the two local wheels with `--constraint artifacts\dist\constraints.txt`;
2. run `prodsimu --verify-install`;
3. verify `optitek.__file__` is under the prod venv `site-packages`;
4. run the stale-install negative check (`-StaleCheck`).

## Legacy environments (unchanged for now)

| Object | Status | Planned action |
|---|---|---|
| conda env `optitek` (3.10.22, editable) | working old dev env | retire/remove in Phase 4 after acceptance |
| `ProdSimuForOptitek\.venv_prod` (3.10.20, old GitHub 0.1.0) | stale | delete in Phase 4; keep for comparison until then |
| `optitek\venv` (incomplete, no interpreter) | broken | delete in Phase 4 |
| conda env `optics` (3.10.20) | general optics env; base of old `.venv_prod` | keep; don't install project pins into it |
| system Python 3.14.10 / conda base / uv 3.14.10 | unrelated usage | keep; never use for this project |
| `003-Workspace\site-packages` | legacy code folder, not an environment | keep as archive; don't add to `PYTHONPATH` |

Cleanup order in Phase 4: delete/retire conda `optitek` first (its editable finder points at the old source dir), then remove old directories and `.venv_prod`; keep `optics`/base/system Python. The Phase 0 backup and history bundle live under `C:\Users\chenc\Backups\`.

## Known permissions/operational notes

- Huawei Drive sync can leave stale files/permissions (e.g. `.git/COMMIT_EDITMSG` once blocked a commit until removed). Git operations should be done when sync is idle; backups are kept on local C:.
- Keep `uv.lock` committed; production dependencies must be constrained from the lock (`uv export --frozen --no-dev --no-emit-workspace --no-hashes`).
- The old `.venv_prod` depends on `envs\optics` via `pyvenv.cfg`; it is not a self-contained production environment.
