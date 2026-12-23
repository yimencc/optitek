"""Smoke tests for the optitek library."""

from __future__ import annotations

import importlib
import subprocess
import sys

import pytest

STUB_NAMES = (
    "load_tif",
    "dump_tif",
    "load_png",
    "dump_png",
    "_load_core",
    "_dump_core",
)


def test_version_is_exposed():
    import optitek

    assert optitek.__version__ == "0.2.0"


@pytest.mark.parametrize("name", STUB_NAMES)
def test_stub_raises_not_implemented(name):
    io = importlib.import_module("optitek.io")
    with pytest.raises(NotImplementedError):
        getattr(io, name)()


def test_io_module_exposes_its_imports():
    io = importlib.import_module("optitek.io")
    import numpy as np
    from skimage.io import imread, imsave

    assert io.np is np
    assert io.imread is imread
    assert io.imsave is imsave


def test_io_import_is_side_effect_free():
    """The old prod package printed a numpy banner on import; the new one must not."""
    proc = subprocess.run(
        [sys.executable, "-c", "import optitek.io"],
        capture_output=True,
        text=True,
        check=False,
    )
    assert proc.returncode == 0, proc.stderr
    assert "numpy version info" not in proc.stdout
    assert proc.stdout.strip() == ""
