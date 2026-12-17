"""Tests for tool/perf/competitors_table.py."""

import contextlib
import importlib.util
import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "competitors_table", Path(__file__).resolve().parents[2] / "tool/perf/competitors_table.py"
)
assert SPEC is not None and SPEC.loader is not None
mod = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(mod)


def scores(perf: int, other: int = 100) -> dict:
    row = {"performance": perf, "accessibility": other, "best-practices": other, "seo": other}
    return {"mobile": dict(row), "desktop": dict(row)}


def write(folder: Path, name: str, data: dict) -> None:
    (folder / f"{name}-gate.json").write_text(json.dumps({"scores": data}), encoding="utf-8")


class CompetitorsTableTest(unittest.TestCase):
    def run_main(self, sites: dict) -> int:
        with tempfile.TemporaryDirectory() as tmp:
            for name, data in sites.items():
                write(Path(tmp), name, data)
            # main prints workflow commands (::error::); keep them out of the job log.
            with contextlib.redirect_stdout(io.StringIO()):
                return mod.main(["x", tmp])

    def test_ahead_passes(self):
        self.assertEqual(self.run_main({"linefm": scores(100), "radio-de": scores(77, 94)}), 0)

    def test_behind_in_one_category_fails(self):
        self.assertEqual(self.run_main({"linefm": scores(90), "radio-de": scores(95, 90)}), 1)

    def test_missing_reference_fails(self):
        self.assertEqual(self.run_main({"radio-de": scores(77)}), 1)

    def test_missing_value_is_ignored(self):
        other = scores(70)
        other["mobile"]["seo"] = None
        self.assertEqual(self.run_main({"linefm": scores(100), "tunein": other}), 0)

    def test_table_has_row_per_site_reference_first(self):
        rows = mod.table({"b": scores(1), "linefm": scores(100), "a": scores(2)}).splitlines()
        self.assertTrue(rows[2].startswith("| **linefm**"))
        self.assertTrue(rows[3].startswith("| a "))


if __name__ == "__main__":
    unittest.main()


class CompetitorsBranchesTest(unittest.TestCase):
    def test_equal_scores_pass(self) -> None:
        sites = {"linefm": scores(90), "radio-de": scores(90)}
        self.assertEqual(CompetitorsTableTest().run_main(sites), 0)

    def test_our_missing_value_is_ignored(self) -> None:
        ours = scores(100)
        ours["mobile"]["seo"] = None
        sites = {"linefm": ours, "tunein": scores(70)}
        self.assertEqual(CompetitorsTableTest().run_main(sites), 0)

    def test_only_reference_site(self) -> None:
        sites = {mod.REFERENCE: scores(90)}
        self.assertEqual(mod.behind(sites), [])
        self.assertIn(mod.REFERENCE, mod.table(sites))

    def test_main_without_summary_env(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            write(Path(tmp), mod.REFERENCE, scores(90))
            with mock.patch.dict(os.environ, {}, clear=True):
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(mod.main(["x", tmp]), 0)

    def test_wrong_argument_count_is_usage_error(self) -> None:
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(mod.main(["x"]), 2)
            self.assertEqual(mod.main(["x", "a", "b"]), 2)

    def test_summary_file_is_written(self) -> None:
        import os
        from unittest import mock

        with tempfile.TemporaryDirectory() as tmp:
            write(Path(tmp), "linefm", scores(100))
            summary = Path(tmp) / "summary.md"
            env = {"GITHUB_STEP_SUMMARY": str(summary)}
            with mock.patch.dict(os.environ, env):
                with contextlib.redirect_stdout(io.StringIO()):
                    code = mod.main(["x", tmp])
            self.assertEqual(code, 0)
            self.assertIn("linefm", summary.read_text(encoding="utf-8"))
