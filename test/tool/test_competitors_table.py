"""Tests for tool/perf/competitors_table.py."""

import contextlib
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path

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
