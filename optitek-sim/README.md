# optitek-sim

Production simulation application for [`optitek`](../optitek/README.md).

- Repository directory: `optitek-sim/`
- Python package / console command: **`prodsimu`**
- Version: `0.1.0`
- Dependency: `optitek>=0.2.0,<0.3` (workspace source in development)

## Commands

Source directory (development or source-only run):

```powershell
python main.py
python -m prodsimu
```

Installed wheel (production simulation):

```powershell
prodsimu
prodsimu --verify-install
```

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

No new environment exists yet. See the repository-level
[`docs/environments.md`](../docs/environments.md) and
[`docs/migration-plan.md`](../docs/migration-plan.md); the final target is
Python 3.13 with an external uv environment.
