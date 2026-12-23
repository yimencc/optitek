# stale_optitek fixture

Minimal old-style `optitek 0.1.0` fixture used only by the production
stale-install negative check (`verify-prod.ps1 -StaleCheck` in Phase 3).

It intentionally has:

- no `__version__` in `optitek/__init__.py`;
- none of the six `optitek.io` functions;
- no runtime dependencies (so it can be installed with `--no-deps` in a clean
  stale-check venv).

It is not part of the `prodsimu` wheel and must not be installed into the
normal development or production environments.
