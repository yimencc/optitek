# optitek

Basic toolkit for optics research.

Version **0.2.0** (monorepo migration snapshot).

## Status

The `io` module currently provides stubs for:

- `load_tif` / `dump_tif`
- `load_png` / `dump_png`
- `_load_core` / `_dump_core`

All six currently raise `NotImplementedError`. `optitek.io` imports `numpy`
and `scikit-image`; these are declared as direct runtime dependencies.

## Installation

In this monorepo, install the workspace from the repository root:

```powershell
uv sync
```

The library can also be built as a standalone wheel:

```powershell
uv build --package optitek --out-dir artifacts\dist
```

## Development

```powershell
uv run pytest
```

See the repository-level `README.md` and `docs/environments.md` for the full
workspace and environment setup.
