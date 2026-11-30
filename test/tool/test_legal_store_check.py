"""Unit tests for tool/legal_store_check.py (standard library only).

Aufruf im Repo-Wurzelverzeichnis:
  python -m unittest discover -s test/tool -p "test_*.py"

The flow as a process (exit codes) is checked by test/tool/legal_store_check_test.dart.
"""

from __future__ import annotations

import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("legal_store_check", ROOT / "tool/legal_store_check.py")
assert _spec is not None and _spec.loader is not None
lsc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(lsc)


class PlaceholderPatternTest(unittest.TestCase):
    """Loose detection."""

    def test_varianten(self) -> None:
        cases = {
            "{{BETREIBER_NAME}}": "BETREIBER_NAME",
            "{{ BETREIBER_NAME }}": "BETREIBER_NAME",
            "{{X-Y}}": "X-Y",
            "{{STRASSE_ÄÖÜ}}": "STRASSE_ÄÖÜ",
            "｛｛VOLLBREIT｝｝": "VOLLBREIT",
            "{　{ X }}": "X",
        }
        for text, name in cases.items():
            with self.subTest(text=text):
                self.assertEqual(lsc.names(f"vor {text} nach"), {name})

    def test_no_false_hits(self) -> None:
        for text in ("{einfach}", "{ {x}", "plural {count, plural, =1{1} other{{count} x}}", "{{\n}}"):
            with self.subTest(text=text):
                self.assertNotIn("", lsc.names(text))

    def test_escape_im_json(self) -> None:
        raw = '{"blocks": [{"type": "p", "text": "\\u007b\\u007bVERSTECKT\\u007d\\u007d"}]}'
        self.assertEqual(lsc.names(raw), set())  # raw not visible ...
        self.assertEqual(lsc.placeholders_in_json(raw), {"VERSTECKT"})  # ... decoded it is

    def test_fill_with_loose_spelling(self) -> None:
        self.assertEqual(lsc.fill('"{{ A }} {{B}}"', {"A": 'x"y'}), '"x\\"y {{B}}"')


class ValuesTest(unittest.TestCase):
    """Only non-empty JSON strings count."""

    def test_only_strings(self) -> None:
        values = {"A": "x", "B": None, "C": 0, "D": False, "E": ["x"], "F": {"x": 1}}
        self.assertEqual(lsc.non_blank(values), {"A": "x"})

    def test_unsichtbare_zeichen(self) -> None:
        for blank in ("", "   ", "​", "﻿", "  ", "　", "‎\t\n"):
            with self.subTest(value=repr(blank)):
                self.assertEqual(lsc.non_blank({"A": blank}), {})
        self.assertEqual(lsc.non_blank({"A": "​x"}), {"A": "​x"})


class RequirementTest(unittest.TestCase):
    """Review finding: lists in requires apply as AND (ga4 variants)."""

    def test_lists_and_ga4(self) -> None:
        self.assertTrue(lsc.requirement_met(["!telemetry", "ga4"], {"ga4"}))
        self.assertFalse(lsc.requirement_met(["!telemetry", "!ga4"], {"ga4"}))
        self.assertTrue(lsc.requirement_met(["!telemetry", "!ga4"], set()))
        self.assertTrue(lsc.requirement_met(["telemetry", "ga4"], {"umami", "ga4"}))
        self.assertFalse(lsc.requirement_met("telemetry", {"ga4"}))


class MainTest(unittest.TestCase):
    """Whole run on a copy of the legal texts."""

    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="lsc"))
        shutil.copytree(ROOT / "assets/legal", self.tmp / "assets/legal")
        self.registry = lsc.load_registry(self.tmp / "assets/legal/placeholders.json")

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp)

    def run_fill(self, values: dict[str, object]) -> int:
        import os

        old = os.environ.get("LEGAL_VALUES_JSON")
        os.environ["LEGAL_VALUES_JSON"] = json.dumps(values)
        try:
            return lsc.main(["--root", str(self.tmp), "--fill"])
        finally:
            if old is None:
                del os.environ["LEGAL_VALUES_JSON"]
            else:
                os.environ["LEGAL_VALUES_JSON"] = old

    def test_all_values_ok(self) -> None:
        self.assertEqual(self.run_fill({k: "X" for k in self.registry}), 0)

    def test_null_and_number_stay_open(self) -> None:
        values: dict[str, object] = {k: "X" for k in self.registry}
        values["BETREIBER_NAME"] = None
        self.assertEqual(self.run_fill(values), 1)
        values["BETREIBER_NAME"] = 0
        self.assertEqual(self.run_fill(values), 1)

    def test_only_zero_width_stays_open(self) -> None:
        values: dict[str, object] = {k: "X" for k in self.registry}
        values["BETREIBER_NAME"] = "​ "
        self.assertEqual(self.run_fill(values), 1)

    def test_escaped_placeholder_is_found(self) -> None:
        path = self.tmp / "assets/legal/de/legal-notice.json"
        doc = json.loads(path.read_text(encoding="utf-8"))
        doc["blocks"].append({"type": "p", "text": "{{GANZ_NEU}}"})
        path.write_text(json.dumps(doc, ensure_ascii=True).replace("{{", "\\u007b\\u007b"), encoding="utf-8")
        self.assertIn("\\u007b\\u007bGANZ_NEU", path.read_text(encoding="utf-8"))
        self.assertEqual(self.run_fill({k: "X" for k in self.registry}), 1)


if __name__ == "__main__":
    unittest.main()
