"""Unit tests for tool/check_apple_sdk.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import plistlib
import tempfile
import unittest
from collections.abc import Mapping
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("cas", ROOT / "tool/check_apple_sdk.py")
assert _spec is not None and _spec.loader is not None
cas = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cas)

GOOD = {"DTSDKName": "iphoneos26.1", "DTPlatformVersion": "26.1", "DTXcode": "2610"}


def make_app(info: Mapping[str, object], macos: bool = False) -> Path:
    app = Path(tempfile.mkdtemp()) / "Runner.app"
    folder = app / "Contents" if macos else app
    folder.mkdir(parents=True)
    with (folder / "Info.plist").open("wb") as handle:
        plistlib.dump(info, handle)
    return app


def run_main(args: list[str]) -> tuple[int, str]:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = cas.main(args)
    return code, out.getvalue()


class CheckTest(unittest.TestCase):
    def test_current_sdk_passes(self) -> None:
        self.assertEqual(cas.check(GOOD, 26), [])

    def test_old_sdk_fails(self) -> None:
        info = {"DTSDKName": "iphoneos18.5", "DTPlatformVersion": "18.5", "DTXcode": "1640"}
        problems = cas.check(info, 26)
        self.assertEqual(len(problems), 2)
        self.assertIn("SDK 26", problems[0])
        self.assertIn("Xcode 26", problems[1])

    def test_missing_keys_fail(self) -> None:
        self.assertEqual(len(cas.check({}, 26)), 2)

    def test_bad_version_strings_fail(self) -> None:
        info = {"DTSDKName": "x", "DTPlatformVersion": "beta", "DTXcode": "26a"}
        problems = cas.check(info, 26)
        self.assertEqual(len(problems), 2)
        self.assertIn("not a version", problems[0])

    def test_major(self) -> None:
        self.assertEqual(cas.major("26"), 26)
        self.assertEqual(cas.major("26.0.1"), 26)


class MainTest(unittest.TestCase):
    def test_ios_bundle_ok(self) -> None:
        code, out = run_main(["--min-major", "26", str(make_app(GOOD))])
        self.assertEqual(code, 0)
        self.assertIn("OK", out)

    def test_macos_bundle_ok(self) -> None:
        info = {"DTSDKName": "macosx26.1", "DTPlatformVersion": "26.1", "DTXcode": "2610"}
        code, _ = run_main([str(make_app(info, macos=True))])
        self.assertEqual(code, 0)

    def test_old_bundle_fails(self) -> None:
        info = {"DTSDKName": "macosx15.5", "DTPlatformVersion": "15.5", "DTXcode": "1640"}
        code, out = run_main([str(make_app(info, macos=True))])
        self.assertEqual(code, 1)
        self.assertIn("::error::", out)

    def test_missing_plist_fails(self) -> None:
        empty = Path(tempfile.mkdtemp()) / "Empty.app"
        empty.mkdir()
        code, out = run_main([str(empty)])
        self.assertEqual(code, 1)
        self.assertIn("no Info.plist", out)

    def test_broken_plist_fails(self) -> None:
        app = Path(tempfile.mkdtemp()) / "Broken.app"
        app.mkdir()
        (app / "Info.plist").write_bytes(b"not a plist")
        code, _ = run_main([str(app)])
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main()
