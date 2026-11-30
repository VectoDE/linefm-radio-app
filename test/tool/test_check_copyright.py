"""Unit tests for tool/check_copyright.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_copyright", ROOT / "tool/check_copyright.py")
assert _spec is not None and _spec.loader is not None
cc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cc)

GOOD_XCCONFIG = (
    "LF_COPYRIGHT_YEARS = 2026\n"
    '#include? "Copyright.xcconfig"\n'
    "PRODUCT_COPYRIGHT = Copyright (c) $(LF_COPYRIGHT_YEARS) LineFM Studios\n"
)


class CheckCopyrightTest(unittest.TestCase):
    def test_repository_is_clean(self) -> None:
        result = subprocess.run([sys.executable, str(ROOT / "tool/check_copyright.py")],
                                capture_output=True, text=True, check=False)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_first_year(self) -> None:
        self.assertEqual(cc.first_year("firstYear: 2026\ncontinuing: true\n"), "2026")
        self.assertEqual(cc.first_year("firstYear: 2026 # first\n"), "2026")
        self.assertIsNone(cc.first_year("firstYear: 2026-2027\n"))
        self.assertIsNone(cc.first_year("firstYear: 26\n"))
        self.assertIsNone(cc.first_year(""))

    def test_continuing(self) -> None:
        self.assertEqual(cc.continuing("continuing: true\n"), "true")
        self.assertEqual(cc.continuing("continuing: false # fixed\n"), "false")
        self.assertIsNone(cc.continuing("continuing: yes\n"))
        self.assertIsNone(cc.continuing(""))

    def test_index_fallback(self) -> None:
        good = "&copy; <!--copyright-years-->2026<!--/copyright-years--> X"
        self.assertEqual(cc.check_index(good, "2026"), [])
        self.assertEqual(len(cc.check_index(good, "2027")), 1)
        self.assertEqual(len(cc.check_index("&copy; __COPYRIGHT_YEARS__", "2026")), 1)

    def test_xcconfig_ok(self) -> None:
        self.assertEqual(cc.check_xcconfig("a", GOOD_XCCONFIG, "2026"), [])

    def test_xcconfig_literal_year_and_stale_fallback(self) -> None:
        bad = GOOD_XCCONFIG.replace("$(LF_COPYRIGHT_YEARS)", "2026-present")
        self.assertEqual(len(cc.check_xcconfig("a", bad, "2026")), 2)
        self.assertEqual(len(cc.check_xcconfig("a", GOOD_XCCONFIG, "2027")), 1)

    def test_reader_flags_year_literal(self) -> None:
        self.assertEqual(cc.check_reader("a", "// copyright.example.yaml\n"), [])
        self.assertEqual(cc.check_reader("a", "import 'copyright_config.dart';", "copyright_config.dart"), [])
        self.assertEqual(len(cc.check_reader("a", "nothing")), 1)
        self.assertEqual(len(cc.check_reader("a", "copyright.example.yaml\nconst int copyrightFirstYear = 2026;")), 1)
        self.assertEqual(len(cc.check_reader("a", "set(LF_COPYRIGHT_FIRST_YEAR 2026)")), 2)

    def test_license_keeps_first_year(self) -> None:
        self.assertEqual(cc.check_license("Copyright (c) 2026-present X", "2026"), [])
        self.assertEqual(len(cc.check_license("Copyright (c) 2025 X", "2026")), 1)

    def test_macos_build_needs_generator(self) -> None:
        self.assertEqual(cc.check_macos_build("a", "flutter build macos"), [
            "a: flutter build macos without " + cc.GENERATOR])
        self.assertEqual(cc.check_macos_build("a", cc.GENERATOR + "\nflutter build macos"), [])


if __name__ == "__main__":
    unittest.main()
