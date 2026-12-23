# optitek-sim

Production simulation application for [`optitek`](../optitek/README.md).

- Repository directory: `optitek-sim/`
- Python package / console command: **`prodsimu`**
- Version: `0.1.0`
- Dependency: `optitek>=0.2.0,<0.3` (workspace source in development)

## Commands

Source directory (development or source-only run):

```powershell
# from optitek-sim/
python main.py
python -m prodsimu
```

Installed wheel (production simulation):

```powershell
prodsimu
prodsimu --verify-install
```

> **Editable-dev caveat:** run `python -m prodsimu` from `optitek-sim/` (or use
> `uv run prodsimu` / `scripts\run.ps1 prodsimu`). Running `python -m prodsimu`
> from the repository root can pick up the root's `optitek/` subproject
> directory as a namespace package ahead of the installed editable library.
> This does not affect installed wheel/production environments.

## Modes

- Default (`prodsimu` / `python -m prodsimu`): smoke check. It imports
  `optitek.io`, prints resolved versions/locations, calls the six `io` stubs and
  expects `NotImplementedError` while the library is still a stub.
- `--verify-install`: strict production check. It requires:
  - `optitek`, `optitek.io`, and `prodsimu` to be loaded from the active
    environment's `site-packages`;
  - both distributions to have metadata and to be non-editable wheel installs;
  - `optitek.__version__` and `prodsimu.__version__` to match their installed
    metadata;
  - the six expected `optitek.io` API functions to exist (the old GitHub 0.1.0
    does not have them).

This check intentionally fails in a source/editable environment. It is meant
for the clean production-simulation venv created in Phase 3.

## Tests and fixtures

- `tests/test_smoke.py` covers the smoke command, `--verify-install` rejection
  in source mode, the console-script declaration, and the stale fixture shape.
- `tests/fixtures/stale_optitek/` is a minimal old-style `optitek 0.1.0`
  (no `__version__`, no `io` functions). It is used by the Phase 3
  `verify-prod.ps1 -StaleCheck` negative test and is never part of the app
  wheel.

## Environment

The Phase 3 external Python 3.13 environments now exist:

- dev: `C:\Users\chenc\envs\optitek-project`
- production simulation: `C:\Users\chenc\envs\optitek-prod-sim`

Run the full local production check from the repository root:

```powershell
.\scripts\verify-prod.ps1 -Recreate -StaleCheck
```

This rebuilds wheels, exports lock-derived constraints, creates a clean prod
venv, installs the local wheels, runs `prodsimu --verify-install`, and verifies
that the old 0.1.0 fixture is rejected. See
[`docs/environments.md`](../docs/environments.md) and
[`docs/migration-plan.md`](../docs/migration-plan.md).
