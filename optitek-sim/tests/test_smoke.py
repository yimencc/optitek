"""Smoke and install-verification tests for the prodsimu application."""

from __future__ import annotations

import subprocess
import sys
import sysconfig
from pathlib import Path

import pytest

import optitek
import prodsimu
from prodsimu.cli import EXPECTED_STUBS

try:
    import tomllib
except ModuleNotFoundError:  # Python < 3.11, only needed for a mixed-env local run
    import tomli as tomllib


def _run_module(*args: str) -> subprocess.CompletedProcess[str]:
    # Run from the app subproject root, not the workspace root: in an editable
    # dev environment the root's `optitek/` subproject directory can otherwise
    # be picked up as a namespace package ahead of the installed library.
    app_root = Path(__file__).resolve().parents[1]
    return subprocess.run(
        [sys.executable, "-m", "prodsimu", *args],
        capture_output=True,
        text=True,
        check=False,
        cwd=app_root,
    )


def test_versions():
    assert optitek.__version__ == "0.2.0"
    assert prodsimu.__version__ == "0.1.0"


def test_smoke_runs_and_calls_stubs():
    proc = _run_module()
    assert proc.returncode == 0, proc.stderr
    assert f"prodsimu {prodsimu.__version__}" in proc.stdout
    assert "optitek version: 0.2.0" in proc.stdout
    for name in EXPECTED_STUBS:
        assert f"{name}() -> NotImplementedError (expected stub)" in proc.stdout
    assert "SMOKE OK" in proc.stdout


def test_console_script_entry_point_is_declared():
    pyproject = Path(__file__).resolve().parents[1] / "pyproject.toml"
    data = tomllib.loads(pyproject.read_text(encoding="utf-8"))
    assert data["project"]["scripts"]["prodsimu"] == "prodsimu.cli:main"


def test_verify_install_rejects_source_imports():
    """In source/editable mode, --verify-install must fail (it is for prod wheels)."""
    purelib = Path(sysconfig.get_paths()["purelib"]).resolve()
    if Path(optitek.__file__).resolve().is_relative_to(purelib):
        pytest.skip("running from a wheel install; source-shadow case is checked in prod")
    proc = _run_module("--verify-install")
    assert proc.returncode == 1
    assert "INSTALL VERIFICATION FAILED" in proc.stderr
    assert "not loaded from site-packages" in proc.stderr


def test_stale_fixture_has_old_shape():
    fixture = Path(__file__).resolve().parent / "fixtures" / "stale_optitek"
    init_text = (fixture / "optitek" / "__init__.py").read_text(encoding="utf-8")
    io_text = (fixture / "optitek" / "io.py").read_text(encoding="utf-8")
    assert "__version__" not in init_text
    for name in EXPECTED_STUBS:
        assert f"def {name}" not in io_text
