# Changelog

## optitek 0.2.0 — 2026-12-23

First release from the `OptitekProject` monorepo.

### Changed

- Imported the original `optitek` Git history into `OptitekProject/optitek-lib/`.
- Bumped version from `0.1.0` to `0.2.0`; the previously published GitHub `0.1.0`
  (commit `23911c9`) had different contents and is not equivalent.
- Replaced the 28-package verbose dependency list with direct runtime
  dependencies (`numpy>=2.2,<3`, `scikit-image>=0.25,<1`); exact workspace
  versions are pinned by `uv.lock` and workspace constraints.
- `requires-python = ">=3.12,<3.14"`; validation baseline is Python 3.13.
- PEP 639 license metadata (`license = "MIT"`, `license-files = ["LICENSE"]`).
- Shallow package layout: `optitek-lib/optitek/`.
- Added tests for `__version__`, the six `io` stubs, the skimage/numpy imports,
  and import side-effect freedom.

### Notes

- `optitek.io` functions remain `NotImplementedError` stubs; this release is
  the migration baseline, not a functional I/O release.

## prodsimu 0.1.0 — 2026-12-23

Initial production simulation application for `optitek`.

### Added

- `prodsimu` package/console script in `OptitekProject/optitek-sim/`.
- Dependency: `optitek>=0.2.0,<0.3`.
- `prodsimu` smoke mode: checks the `optitek` API and calls the six stubs.
- `prodsimu --verify-install`: requires wheel-installed packages inside the
  active environment's `site-packages`, matching metadata versions, and the
  six expected `optitek.io` functions; rejects editable/source installs.
- Source-only `optitek-sim/main.py` compatibility shim.
- Stale-install fixture (`tests/fixtures/stale_optitek/`, old-style 0.1.0)
  used by the production verification negative check.

## Release artifacts

Artifacts are built by `scripts/build-wheels.ps1` into `artifacts/dist/`:

- `optitek-0.2.0-py3-none-any.whl` / `optitek-0.2.0.tar.gz`
- `prodsimu-0.1.0-py3-none-any.whl` / `prodsimu-0.1.0.tar.gz`
- `constraints.txt` (runtime dependency constraints exported from `uv.lock`)

Tags: `optitek-v0.2.0`, `prodsimu-v0.1.0`. The release workflow publishes the
compatible bundle (both distributions + constraints) for either tag.

Repository: https://github.com/yimencc/optitek (`main` = monorepo).

Releases:

- https://github.com/yimencc/optitek/releases/tag/optitek-v0.2.0
- https://github.com/yimencc/optitek/releases/tag/prodsimu-v0.1.0

Git install for the library (pin tag + subdirectory):

```text
pip install "git+https://github.com/yimencc/optitek.git@optitek-v0.2.0#subdirectory=optitek-lib"
```

The old unscoped `git+https://github.com/yimencc/optitek.git` URL now points at
the monorepo root; use the release wheel or the pinned subdirectory URL above.
