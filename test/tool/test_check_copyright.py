"""Unit tests for tool/check_copyright.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import io
import runpy
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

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

    def test_reader_skips_comment_lines(self) -> None:
        text = "copyright.example.yaml\n# firstYear = 2026\n  // FIRST_YEAR = 2026\n"
        self.assertEqual(cc.check_reader("a", text), [])

    def test_xcconfig_requires_include_and_variable(self) -> None:
        missing = GOOD_XCCONFIG.replace('#include? "Copyright.xcconfig"\n', "")
        self.assertEqual(cc.check_xcconfig("a", missing, "2026"),
                         ['a: missing #include? "Copyright.xcconfig"'])
        none = "PRODUCT_COPYRIGHT = Copyright\n"
        self.assertEqual(len(cc.check_xcconfig("a", none, "2026")), 3)

    def test_license_without_copyright_line(self) -> None:
        self.assertEqual(cc.check_license("MIT License\n", "2026"), ["LICENSE: no copyright line"])

    def test_macos_build_ignores_other_builds(self) -> None:
        self.assertEqual(cc.check_macos_build("a", "flutter build web"), [])

    def test_read_uses_repository_root(self) -> None:
        self.assertIn("firstYear", cc.read("config/copyright.example.yaml"))


class MainTest(unittest.TestCase):
    """Runs main() against a throw-away repository tree."""

    def build_tree(self, root: Path, *, yaml: str | None = "firstYear: 2026\ncontinuing: true\n") -> None:
        files = {
            "config/copyright.example.yaml": "firstYear: 2026\ncontinuing: true\n",
            "tool/copyright_config.dart": "// copyright.example.yaml\n",
            "cmake/copyright.cmake": "# copyright.example.yaml\n",
            "tool/web_postbuild.dart": "import 'copyright_config.dart';\n",
            cc.GENERATOR: "import 'copyright_config.dart';\n",
            cc.INDEX: "<!--copyright-years-->2026<!--/copyright-years-->",
            "LICENSE": "Copyright (c) 2026-present X\n",
        }
        if yaml is not None:
            files["config/copyright.yaml"] = yaml
        for rel in cc.XCCONFIGS:
            files[rel] = GOOD_XCCONFIG
        for rel in cc.MACOS_BUILDS:
            files[rel] = "flutter build macos\n" + cc.GENERATOR + "\n"
        for rel, content in files.items():
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")

    def run_main(self, root: Path) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(cc, "ROOT", root), redirect_stdout(out), redirect_stderr(err):
            code = cc.main()
        return code, out.getvalue(), err.getvalue()

    def test_clean_tree_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            self.build_tree(Path(tmp))
            code, out, _ = self.run_main(Path(tmp))
        self.assertEqual(code, 0)
        self.assertIn("one source (config/copyright.yaml, 2026)", out)

    def test_falls_back_to_example_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            self.build_tree(Path(tmp), yaml=None)
            code, out, _ = self.run_main(Path(tmp))
        self.assertEqual(code, 0)
        self.assertIn("config/copyright.example.yaml", out)

    def test_source_without_year_or_continuing_fails(self) -> None:
        for bad in ("continuing: true\n", "firstYear: 2026\n"):
            with tempfile.TemporaryDirectory() as tmp:
                self.build_tree(Path(tmp), yaml=bad)
                code, out, err = self.run_main(Path(tmp))
            self.assertEqual(code, 1)
            self.assertIn("needs firstYear", err)
            self.assertEqual(out, "")

    def test_findings_are_listed_and_counted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.build_tree(root)
            (root / "LICENSE").write_text("Copyright (c) 2020 X\n", encoding="utf-8")
            (root / "tool/build.sh").write_text("flutter build macos\n", encoding="utf-8")
            code, out, err = self.run_main(root)
        self.assertEqual(code, 1)
        self.assertIn("LICENSE: copyright line must start with 2026", out)
        self.assertIn("tool/build.sh: flutter build macos without", out)
        self.assertIn("2 copyright finding(s).", err)

    def test_script_entry_point_exits_with_main_status(self) -> None:
        with mock.patch.object(sys, "argv", ["check_copyright.py"]), \
                redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(ROOT / "tool/check_copyright.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
