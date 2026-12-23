# OptitekProject

`OptitekProject` is the monorepo for the **optitek** optics research toolkit and its production simulation application.

Current stage: **Phase 4 complete** — the monorepo is published to [`yimencc/optitek`](https://github.com/yimencc/optitek) (`main`, `optitek-v0.2.0`, `prodsimu-v0.1.0`); CI and both Release workflows succeeded, and old environments/directories have been retired/archived.

Repository: **https://github.com/yimencc/optitek**

Releases: [optitek-v0.2.0](https://github.com/yimencc/optitek/releases/tag/optitek-v0.2.0) · [prodsimu-v0.1.0](https://github.com/yimencc/optitek/releases/tag/prodsimu-v0.1.0)

> The repository URL is unchanged from the old library repository; the root is
> now the `OptitekProject` monorepo. To install the library from Git, pin the
> release tag and subdirectory:
> `pip install "git+https://github.com/yimencc/optitek.git@optitek-v0.2.0#subdirectory=optitek-lib"`
> Prefer the release wheel for production.

## Repository layout (current)

```text
OptitekProject/
├─ .github/workflows/
│  ├─ ci.yml                # test (3.13/3.12), build, prod verification
│  └─ release.yml           # tag -> verify -> GitHub Release bundle
├─ optitek-lib/             # library subproject (history preserved)
│  ├─ optitek/              # Python package (shallow layout, no src/)
│  │  ├─ __init__.py
│  │  └─ io.py
│  ├─ tests/
│  ├─ pyproject.toml
│  ├─ README.md
│  └─ LICENSE
├─ optitek-sim/             # production simulation app (package/command: prodsimu)
│  ├─ prodsimu/             # Python package
│  │  ├─ __init__.py
│  │  ├─ __main__.py
│  │  └─ cli.py
│  ├─ tests/
│  │  └─ fixtures/stale_optitek/
│  ├─ main.py               # source-only compatibility shim
│  ├─ pyproject.toml
│  └─ README.md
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
│  ├─ build-wheels.ps1
│  └─ verify-prod.ps1
├─ pyproject.toml           # uv workspace root (virtual; not published)
├─ uv.lock
├─ CHANGELOG.md
├─ .python-version          # 3.13
├─ .gitignore
└─ LICENSE
```

## Environment

- Python: **3.13** (package metadata: `>=3.12,<3.14`).
- Environments live outside the sync drive:
  - dev: `C:\Users\chenc\envs\optitek-project`
  - prod-sim: `C:\Users\chenc\envs\optitek-prod-sim`
- The workspace uses **uv**; `uv.lock` is generated and committed. The Python 3.13 dev/prod environments already exist at the paths above.

See [docs/environments.md](docs/environments.md) for the full environment policy and [docs/migration-plan.md](docs/migration-plan.md) for the migration plan and current phase status.

## Quick start

```powershell
# From the repository root; sets UV_PROJECT_ENVIRONMENT and syncs/ tests
.\scripts\bootstrap.ps1

# Run a command inside the workspace environment
.\scripts\run.ps1 pytest -q

# Build wheels + export lock-derived constraints
.\scripts\build-wheels.ps1

# Full clean production verification (wheels + constraints + stale check)
.\scripts\verify-prod.ps1 -Recreate -StaleCheck
```

Old conda `optitek`, old `.venv_prod`, and the broken `venv` have been removed; the old `optitek` and `ProdSimuForOptitek` directories were moved to `H:\Huawei Drive\004-Archives\optitek-pre-monorepo-20261216-143458\`.

## Library status

`optitek` is at **0.2.0**. The `io` module currently exposes stubs for:

`load_tif`, `dump_tif`, `load_png`, `dump_png`, `_load_core`, `_dump_core`

`optitek.io` imports `numpy` and `scikit-image`; the runtime dependencies are declared in `optitek/pyproject.toml`.

## Application status

`prodsimu` is at **0.1.0** in `optitek-sim/` and depends on `optitek>=0.2.0,<0.3`.

```powershell
# From optitek-sim/:
python -m prodsimu                  # smoke: checks optitek API and calls stubs
python -m prodsimu --verify-install # production wheel check (expected to fail in dev)
```

`main.py` keeps the old `python main.py` source workflow; installed environments
use the `prodsimu` console script. `--verify-install` requires both packages to
be wheel-installed from the active environment's `site-packages` and rejects the
old 0.1.0 `optitek` API shape.

The library subproject directory is `optitek-lib/` (package name remains
`optitek`), so the repository root contains no `optitek/` directory that could
shadow the editable package during `python -c "import optitek"` or
`python -m prodsimu`.

## Documentation

- [Architecture](docs/architecture.md)
- [Environments](docs/environments.md)
- [Migration plan and status](docs/migration-plan.md)
- [Development notes (archived)](docs/development-notes.md)
- [Roadmap](docs/roadmap.md)
- [Changelog](CHANGELOG.md)

## License

MIT
