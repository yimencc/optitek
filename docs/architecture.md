# Architecture

## Goal

One repository (`OptitekProject`) for:

1. **`optitek`** — a reusable optics research library (third-party package shape);
2. **`optitek-sim`** — the production simulation application that consumes `optitek` (added in Phase 2; Python package/command name is `prodsimu`).

The dependency direction is strictly:

```text
optitek-sim  ──►  optitek
```

`optitek` must never import or depend on the application.

## Layout principles

- **Shallow layout**: subprojects sit directly under the repository root; each Python package sits directly under its subproject. No `packages/`, `apps/`, or `src/` nesting.
- **Single workspace, single lockfile**: uv resolves one workspace (`uv.lock`) with one dev environment; the library and app have separate `pyproject.toml` metadata and separate versions.
- **Library stays publishable**: `optitek` declares only its direct runtime dependencies; version pinning for this repository is done by `uv.lock` + workspace constraints, not by hard-pinning every transitive package in the library metadata.
- **Dev vs production simulation**: development installs packages editable; production simulation installs built wheels into a clean environment and checks that imports come from `site-packages`.
- **Environments are not stored in the repo or on the sync drive**: they live under `C:\Users\chenc\envs\`.

## Target structure

```text
OptitekProject/
├─ optitek-lib/                  # library subproject (package: optitek)
│  ├─ optitek/                   # Python package
│  │  ├─ __init__.py
│  │  └─ io.py
│  ├─ tests/
│  ├─ pyproject.toml
│  ├─ README.md
│  └─ LICENSE
├─ optitek-sim/                  # application subproject (Phase 2)
│  ├─ prodsimu/                  # Python package; command "prodsimu"
│  ├─ tests/
│  ├─ main.py                    # source-only compatibility shim
│  ├─ pyproject.toml
│  └─ README.md
├─ docs/
├─ scripts/
├─ pyproject.toml                # uv virtual workspace root
├─ uv.lock                       # generated/committed in Phase 3
└─ artifacts/                    # ignored: wheels, constraints, reports
```

## Versioning and releases

- `optitek` uses its own version (currently **0.2.0**; bumped from 0.1.0 because the old 0.1.0 installed from GitHub had different contents).
- `prodsimu` (the app) uses its own version and depends on a compatible `optitek` range (planned: `optitek>=0.2.0,<0.3`).
- Tags: `optitek-v0.2.0`, `prodsimu-v0.1.0`.
- The library can be published as a wheel/sdist independently from the app. The app wheel records a normal `Requires-Dist: optitek...` requirement; workspace sources are only used during development.

## Validation strategy

- **Development**: `uv run pytest` with both packages editable.
- **Production simulation**: install two locally built wheels with lock-derived constraints into a clean venv; then run `prodsimu --verify-install` (API/version/path checks) and a negative stale-install check.
- **Stale guard**: the old `optitek 0.1.0` (from GitHub commit `23911c9`) has no `__version__` and none of the six `io` functions; the guard must reject it.

## Current status

- Phase 1: **complete** — root repository, `optitek` imported with history, docs and scripts prepared.
- Phase 2: **complete** — `optitek-sim/` added with the `prodsimu` package, CLI, `main.py` shim, tests, and stale fixture; workspace members/testpaths updated. No new environment, no cleanup yet.
- Phase 3: **complete** — Python 3.13 dev/prod environments, `uv.lock`, 14 tests passing, wheels built, clean production verification passed, stale 0.1.0 rejected. Library subproject directory renamed to `optitek-lib/` to avoid root namespace shadowing.
- Phase 4: **complete** — CI/release workflows (`ci.yml`, `release.yml`), changelog, old-environment retirement and old-directory archive done. Monorepo pushed to the existing `https://github.com/yimencc/optitek` repository (`main`, `optitek-v0.2.0`, `prodsimu-v0.1.0`); CI and both Release workflows succeeded and published the wheels/sdists/constraints; the old repository URL is now the monorepo.

See [migration-plan.md](migration-plan.md) for detailed commands, evidence, and acceptance gates.
