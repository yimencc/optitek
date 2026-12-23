# OptitekProject

`OptitekProject` is the monorepo for the **optitek** optics research toolkit and its production simulation application.

Current stage: **Phase 1 complete** — the `optitek` library has been imported with its Git history, docs and packaging are in place. Next: **Phase 2** (add `optitek-sim/`); the Python 3.13 environment is created in Phase 3.

## Repository layout (current)

```text
OptitekProject/
├─ optitek/                 # library subproject (history preserved)
│  ├─ optitek/              # Python package (shallow layout, no src/)
│  │  ├─ __init__.py
│  │  └─ io.py
│  ├─ tests/
│  ├─ pyproject.toml
│  ├─ README.md
│  └─ LICENSE
├─ docs/
│  ├─ architecture.md
│  ├─ environments.md
│  ├─ migration-plan.md
│  ├─ development-notes.md
│  └─ roadmap.md
├─ scripts/
│  ├─ use-env.ps1
│  ├─ run.ps1
│  ├─ bootstrap.ps1
│  └─ build-wheels.ps1
├─ pyproject.toml           # uv workspace root (virtual; not published)
├─ .python-version          # 3.13
├─ .gitignore
└─ LICENSE
```

Phase 2 will add:

```text
optitek-sim/                # production simulation app (package/command: prodsimu)
```

## Environment

- Python: **3.13** (package metadata: `>=3.12,<3.14`).
- Environments live outside the sync drive:
  - dev: `C:\Users\chenc\envs\optitek-project`
  - prod-sim: `C:\Users\chenc\envs\optitek-prod-sim`
- The workspace uses **uv**; `uv.lock` will be generated and committed in Phase 3.

See [docs/environments.md](docs/environments.md) for the full environment policy and [docs/migration-plan.md](docs/migration-plan.md) for the migration plan and current phase status.

## Quick start (after Phase 3 environment setup)

```powershell
# From the repository root; sets UV_PROJECT_ENVIRONMENT and syncs/ tests
.\scripts\bootstrap.ps1

# Run a command inside the workspace environment
.\scripts\run.ps1 pytest -q

# Build wheels + export lock-derived constraints
.\scripts\build-wheels.ps1
```

The new Python environment has **not** been created yet; these commands are prepared for Phase 3. The existing conda `optitek` environment and `.venv_prod` are left untouched until acceptance.

## Library status

`optitek` is at **0.2.0**. The `io` module currently exposes stubs for:

`load_tif`, `dump_tif`, `load_png`, `dump_png`, `_load_core`, `_dump_core`

`optitek.io` imports `numpy` and `scikit-image`; the runtime dependencies are declared in `optitek/pyproject.toml`.

## Documentation

- [Architecture](docs/architecture.md)
- [Environments](docs/environments.md)
- [Migration plan and status](docs/migration-plan.md)
- [Development notes (archived)](docs/development-notes.md)
- [Roadmap](docs/roadmap.md)

## License

MIT
