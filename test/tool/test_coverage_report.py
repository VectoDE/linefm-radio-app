"""Unit tests for tool/coverage_report.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import os
import runpy
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool/coverage_report.py"
_spec = importlib.util.spec_from_file_location("coverage_report", SCRIPT)
assert _spec is not None and _spec.loader is not None
cr = importlib.util.module_from_spec(_spec)
# dataclasses look the module up while the class is created.
sys.modules[_spec.name] = cr
_spec.loader.exec_module(cr)

# Regression input for genhtml "branchcov but no linecov".
LCOV = """SF:lib/a.dart
FN:1,f
DA:1,1
DA:2,1
BRDA:2,0,0,1
BRDA:5,0,0,-
BRDA:5,0,1,1
DA:7,3
BRDA:7,0,0,-
BRDA:7,0,1,-
DA:9,0
BRDA:9,0,0,1
BRF:6
BRH:3
LF:4
LH:3
end_of_record
SF:lib/l10n/gen/x.dart
DA:1,1
LF:1
LH:1
end_of_record
"""


def run_main(args: list[str]) -> tuple[int, str]:
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        code = cr.main(args)
    return code, buf.getvalue()


class NormalizeTest(unittest.TestCase):
    def test_windows_backslashes_become_relative(self) -> None:
        self.assertEqual(cr.normalize(r"lib\a\b.dart", "C:/x", ""), "lib/a/b.dart")
        self.assertEqual(
            cr.normalize(r"C:\X\repo\lib\a.dart", r"c:\x\repo", ""), "lib/a.dart"
        )

    def test_prefix_only_for_relative_paths(self) -> None:
        self.assertEqual(
            cr.normalize("lib/a.dart", "/r", "installer/ui/"), "installer/ui/lib/a.dart"
        )
        self.assertEqual(
            cr.normalize("/other/lib/a.dart", "/r", "p/"), "/other/lib/a.dart"
        )
        self.assertEqual(cr.normalize("/r/lib/a.dart", "/r", "p/"), "p/lib/a.dart")


class ParseMergeTest(unittest.TestCase):
    def test_lines_before_a_source_are_ignored_and_duplicates_add_up(self) -> None:
        recs = cr.parse(
            "TN:\nDA:1,1\nSF:a\nDA:1,1\nDA:1,2\n\nend_of_record\n", "/r", ""
        )
        self.assertEqual(len(recs), 1)
        self.assertEqual(recs[0].lines, {1: 3})

    def test_generated_code_is_dropped_and_first_file_wins(self) -> None:
        base = "SF:lib/a.dart\nDA:1,1\nend_of_record\nSF:lib/a.dart\nDA:2,0\nend_of_record\n"
        extra = "SF:lib/a.dart\nDA:1,0\nend_of_record\nSF:lib/b.dart\nDA:1,0\nend_of_record\n"
        recs = cr.merge([base, extra, LCOV], "/r", "")
        self.assertEqual([r.path for r in recs], ["lib/a.dart", "lib/b.dart"])
        # The second record of the same file in the same lcov replaces the first.
        self.assertEqual(recs[0].lines, {2: 0})

    def test_add_sums_hits_and_adds_new_files(self) -> None:
        base = cr.merge(
            [
                "SF:lib/a.dart\nDA:1,1\nDA:2,0\nBRDA:2,0,0,-\nBRDA:2,0,1,-\nend_of_record\n"
            ],
            "/r",
            "",
        )
        extra = (
            "SF:lib/a.dart\nDA:2,4\nBRDA:2,0,0,2\nend_of_record\n"
            "SF:lib/l10n/gen/x.dart\nDA:1,1\nend_of_record\n"
            "SF:lib/b.dart\nDA:1,0\nend_of_record\n"
        )
        again = "SF:lib/a.dart\nBRDA:2,0,0,1\nBRDA:2,0,1,-\nend_of_record\n"
        recs = cr.add(base, [extra, again], "/r", "")
        self.assertEqual([r.path for r in recs], ["lib/a.dart", "lib/b.dart"])
        self.assertEqual(recs[0].lines, {1: 1, 2: 4})
        self.assertEqual(recs[0].branches, {(2, "0", "0"): 3, (2, "0", "1"): None})

    def test_inconsistent_branches_are_dropped(self) -> None:
        text = cr.render_lcov(cr.merge([LCOV], "/r", ""))
        self.assertIn("BRDA:2,0,0,1", text)
        self.assertNotIn("BRDA:5,", text)  # no line record
        self.assertNotIn("BRDA:7,", text)  # line hit, no branch taken
        self.assertNotIn("BRDA:9,", text)  # branch taken, line not hit
        self.assertIn("FN:1,f", text)
        self.assertIn("BRF:1\nBRH:1\nLF:4\nLH:3", text)
        self.assertNotIn("l10n/gen", text)

    def test_untaken_branch_is_kept_as_dash(self) -> None:
        recs = cr.parse("SF:a\nDA:1,0\nBRDA:1,0,0,-\nend_of_record\n", "/r", "")
        self.assertIn("BRDA:1,0,0,-\nBRF:1\nBRH:0", cr.render_lcov(recs))


class FormatTest(unittest.TestCase):
    def test_ranges(self) -> None:
        self.assertEqual(cr.ranges([]), "")
        self.assertEqual(cr.ranges([1, 2, 3, 5, 7, 8]), "1-3, 5, 7-8")
        self.assertEqual(cr.ranges([1, 3, 5], limit=2), "1, 3, ... (3 ranges)")

    def test_pct_and_branches(self) -> None:
        self.assertEqual(cr.pct(0, 0), 100.0)
        self.assertEqual(cr.pct(1, 4), 25.0)
        self.assertEqual(cr.fmt_branches(0, 0), "n/a")
        self.assertEqual(cr.fmt_branches(1, 2), "50.0 % (1/2)")


class MainTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        old = os.getcwd()
        os.chdir(self.dir)
        self.addCleanup(os.chdir, old)
        (self.dir / "lib/l10n/gen").mkdir(parents=True)
        for name in ("a.dart", "b.dart", "facade.dart", "l10n/gen/x.dart", "notes.txt"):
            (self.dir / "lib" / name).write_text("", encoding="utf-8")

    def write(self, name: str, text: str) -> str:
        (self.dir / name).write_text(text, encoding="utf-8")
        return name

    def test_report_without_minimum(self) -> None:
        a = self.write("a.info", LCOV)
        b = self.write("b.info", "SF:lib\\b.dart\nDA:1,1\nend_of_record\n")
        code, out = run_main(
            ["--lcov", a, "--lcov", b, "--out", "rep", "--scan", "lib"]
        )
        self.assertEqual(code, 0)
        self.assertEqual(out, "lines=80.00\nbranches=100.00\n")
        md = (self.dir / "rep/summary.md").read_text(encoding="utf-8")
        self.assertIn("| `lib/a.dart` | 75.0 % (3/4) | 100.0 % (1/1) | 9 |", md)
        self.assertIn("| `lib/b.dart` | 100.0 % (1/1) | n/a | - |", md)
        self.assertNotIn("Below the minimum", md)
        self.assertEqual(
            (self.dir / "rep/unmeasured.txt").read_text(encoding="utf-8"),
            "lib/facade.dart\n",
        )
        self.assertIn("- `lib/facade.dart`", md)

    def test_unmeasured_file_with_code_fails(self) -> None:
        a = self.write("a.info", "SF:lib/a.dart\nDA:1,1\nend_of_record\n")
        args = [
            "--lcov",
            a,
            "--out",
            "rep",
            "--scan",
            "lib",
            "--must-measure",
            r"facade\.dart$",
        ]
        code, out = run_main(args)
        self.assertEqual(code, 1)
        self.assertIn("::error file=lib/facade.dart::lib/: no measurement data", out)

    def test_gate_fails_below_minimum(self) -> None:
        a = self.write("a.info", LCOV)
        code, out = run_main(
            ["--lcov", a, "--out", "rep", "--min", "100", "--title", "T"]
        )
        self.assertEqual(code, 1)
        self.assertIn(
            "::error file=lib/a.dart::T: lines 75.00 %, branches 100.00 %, below 100 % (missing: 9)",
            out,
        )
        md = (self.dir / "rep/summary.md").read_text(encoding="utf-8")
        self.assertIn("**Below the minimum:** 1 file(s)", md)
        self.assertNotIn("Without measurement data", md)

    def test_add_option_closes_define_only_lines(self) -> None:
        a = self.write("a.info", "SF:x.py\nDA:1,1\nDA:2,0\nend_of_record\n")
        b = self.write("b.info", "SF:x.py\nDA:2,1\nend_of_record\n")
        code, out = run_main(["--lcov", a, "--add", b, "--out", "rep", "--min", "100"])
        self.assertEqual(code, 0)
        self.assertEqual(out, "lines=100.00\nbranches=n/a\n")

    def test_gate_fails_on_missing_branches(self) -> None:
        a = self.write(
            "a.info", "SF:x.py\nDA:1,1\nBRDA:1,0,0,1\nBRDA:1,0,1,0\nend_of_record\n"
        )
        code, out = run_main(["--lcov", a, "--out", "rep", "--min", "100"])
        self.assertEqual(code, 1)
        self.assertIn("branches 50.00 %", out)
        self.assertIn("(missing: -)", out)

    def test_gate_passes_at_full_coverage(self) -> None:
        a = self.write("a.info", "SF:x.py\nDA:1,1\nBRDA:1,0,0,1\nend_of_record\n")
        code, out = run_main(
            ["--lcov", a, "--out", "rep", "--min", "100", "--prefix", "p/"]
        )
        self.assertEqual(code, 0)
        self.assertIn(
            "SF:p/x.py",
            (self.dir / "rep/lcov.filtered.info").read_text(encoding="utf-8"),
        )
        self.assertEqual(out, "lines=100.00\nbranches=100.00\n")

    def test_gate_fails_without_measured_files(self) -> None:
        a = self.write("a.info", "")
        code, out = run_main(["--lcov", a, "--out", "rep", "--min", "100"])
        self.assertEqual(code, 1)
        self.assertEqual(
            out, "lines=0.00\nbranches=n/a\n::error::lib/: no measured file\n"
        )

    def test_missing_lcov_file_fails(self) -> None:
        code, out = run_main(["--lcov", "nope.info", "--out", "rep"])
        self.assertEqual(code, 1)
        self.assertEqual(out, "::error::lcov file missing: nope.info\n")

    def test_runs_as_script(self) -> None:
        a = self.write("a.info", "SF:x.py\nDA:1,1\nend_of_record\n")
        argv = ["coverage_report.py", "--lcov", a, "--out", "rep"]
        with mock.patch.object(sys, "argv", argv), contextlib.redirect_stdout(
            io.StringIO()
        ):
            with self.assertRaises(SystemExit) as ctx:
                runpy.run_path(str(SCRIPT), run_name="__main__")
        self.assertEqual(ctx.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
