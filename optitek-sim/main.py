"""Source-only compatibility shim for the old ``python main.py`` workflow.

Installed environments should use the ``prodsimu`` console script or
``python -m prodsimu``. This file is not included in the wheel.
"""

from prodsimu.cli import main

if __name__ == "__main__":
    raise SystemExit(main())
