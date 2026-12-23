"""Command-line entry point for prodsimu.

Modes:

* default (smoke): import ``optitek.io``, call every stub (expecting
  ``NotImplementedError``), and print resolved versions/locations. Works in
  source, editable, and wheel environments.
* ``--verify-install``: strict production check. Fails if ``optitek`` is stale
  (e.g. the old 0.1.0 package without stubs), loaded from outside the active
  environment's site-packages, or installed as an editable/path install.
  This is expected to fail in a source/editable development environment.
"""

from __future__ import annotations

import argparse
import importlib.metadata
import json
import sys
import sysconfig
from pathlib import Path

import optitek
import prodsimu
from optitek import io as optitek_io

EXPECTED_STUBS = (
    "load_tif",
    "dump_tif",
    "load_png",
    "dump_png",
    "_load_core",
    "_dump_core",
)


def _resolved_file(module) -> Path | None:
    path = getattr(module, "__file__", None)
    if path is None:
        return None
    return Path(path).resolve()


def _purelib() -> Path:
    return Path(sysconfig.get_paths()["purelib"]).resolve()


def _is_under(path: Path | None, parent: Path) -> bool:
    if path is None:
        return False
    try:
        path.relative_to(parent)
    except ValueError:
        return False
    return True


def _is_editable(dist_name: str) -> bool:
    try:
        dist = importlib.metadata.distribution(dist_name)
    except importlib.metadata.PackageNotFoundError:
        return False
    raw = dist.read_text("direct_url.json")
    if not raw:
        return False
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        return False
    return bool(data.get("dir_info", {}).get("editable", False))


def stale_problems() -> list[str]:
    """Reasons the imported optitek looks stale or incompatible.

    The old production install (GitHub commit 23911c9) only imported numpy and
    printed a banner at import time; it has none of the six stub functions and
    no ``__version__`` attribute. These checks therefore fail loudly for stale
    artifacts.
    """
    problems: list[str] = []
    missing = [name for name in EXPECTED_STUBS if not hasattr(optitek_io, name)]
    if missing:
        problems.append(
            "optitek.io is missing expected API: "
            + ", ".join(missing)
            + f" (loaded from {_resolved_file(optitek_io)})"
        )
    if not hasattr(optitek, "__version__"):
        problems.append(
            "optitek has no __version__ attribute "
            f"(loaded from {_resolved_file(optitek)})"
        )
    return problems


def run_smoke() -> int:
    problems = stale_problems()
    if problems:
        print("SMOKE FAILED: stale or incompatible optitek detected", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        print(
            "  - hint: build/install the optitek wheel from artifacts\\dist and re-run.",
            file=sys.stderr,
        )
        return 1

    try:
        optitek_metadata_version = importlib.metadata.version("optitek")
    except importlib.metadata.PackageNotFoundError:
        optitek_metadata_version = "not installed"

    print(f"prodsimu {prodsimu.__version__}")
    print(
        f"optitek version: {optitek.__version__} "
        f"(metadata: {optitek_metadata_version})"
    )
    print(f"optitek file: {_resolved_file(optitek)}")
    print(f"optitek.io file: {_resolved_file(optitek_io)}")
    for name in EXPECTED_STUBS:
        func = getattr(optitek_io, name)
        try:
            func()
        except NotImplementedError:
            print(f"{name}() -> NotImplementedError (expected stub)")
        else:
            print(f"{name}() -> unexpectedly returned", file=sys.stderr)
            return 1
    print("SMOKE OK")
    return 0


def verify_install() -> int:
    problems = stale_problems()
    purelib = _purelib()

    for label, module in (
        ("optitek", optitek),
        ("optitek.io", optitek_io),
        ("prodsimu", prodsimu),
    ):
        path = _resolved_file(module)
        if not _is_under(path, purelib):
            problems.append(
                f"{label} not loaded from site-packages: {path} "
                f"(expected under {purelib})"
            )

    metadata_versions: dict[str, str] = {}
    for dist_name in ("optitek", "prodsimu"):
        try:
            version = importlib.metadata.version(dist_name)
        except importlib.metadata.PackageNotFoundError:
            problems.append(f"{dist_name} distribution metadata not found")
            continue
        metadata_versions[dist_name] = version
        print(f"{dist_name} metadata version: {version}")
        if _is_editable(dist_name):
            problems.append(
                f"{dist_name} is installed as editable; expected a wheel install"
            )

    for dist_name, module in (("optitek", optitek), ("prodsimu", prodsimu)):
        if dist_name in metadata_versions:
            actual = getattr(module, "__version__", None)
            if actual != metadata_versions[dist_name]:
                problems.append(
                    f"{dist_name}.__version__ {actual!r} != installed metadata "
                    f"{metadata_versions[dist_name]!r}"
                )

    if problems:
        print("INSTALL VERIFICATION FAILED:", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1

    print(
        "INSTALL VERIFIED: optitek and prodsimu are wheel-installed in "
        f"{sys.prefix}"
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="prodsimu",
        description="Production simulation smoke runner / install verifier for optitek.",
    )
    parser.add_argument(
        "--verify-install",
        action="store_true",
        help=(
            "strict production check: require wheel installs inside "
            "site-packages and reject stale/editable/source imports"
        ),
    )
    args = parser.parse_args(argv)
    if args.verify_install:
        return verify_install()
    return run_smoke()
