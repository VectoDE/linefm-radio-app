"""Unit tests for tool/observatory_check.py (standard library only, no network).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("observatory_check", ROOT / "tool/observatory_check.py")
assert _spec is not None and _spec.loader is not None
oc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(oc)

GOOD = {
    "grade": "A+",
    "score": 105,
    "tests_passed": 10,
    "tests_failed": 0,
    "details_url": "https://developer.mozilla.org/en-US/observatory/analyze?host=app.example.org",
}


class HostTest(unittest.TestCase):
    def test_accepts_https_base(self) -> None:
        self.assertEqual(oc.host_of("https://App.Example.org/"), "app.example.org")

    def test_rejects_http_and_paths(self) -> None:
        for bad in ("http://app.example.org", "https://app.example.org/x", "app.example.org"):
            with self.assertRaises(ValueError, msg=bad):
                oc.host_of(bad)


class ParseTest(unittest.TestCase):
    def test_good_answer(self) -> None:
        result = oc.parse(GOOD)
        self.assertEqual((result.grade, result.score, result.tests_failed), ("A+", 105, 0))

    def test_error_answer(self) -> None:
        with self.assertRaises(ValueError):
            oc.parse({"error": "invalid-hostname", "message": "bad host"})

    def test_missing_fields(self) -> None:
        with self.assertRaises(ValueError):
            oc.parse({"grade": "A"})


class EvaluateTest(unittest.TestCase):
    def test_a_plus_passes(self) -> None:
        self.assertEqual(oc.evaluate(oc.parse(GOOD), 100), [])

    def test_low_score_and_failed_tests(self) -> None:
        result = oc.parse({**GOOD, "grade": "B", "score": 70, "tests_failed": 2})
        problems = oc.evaluate(result, 100)
        self.assertEqual(len(problems), 2)
        self.assertIn("below 100", problems[0])


class MainTest(unittest.TestCase):
    def test_exit_codes(self) -> None:
        with mock.patch.object(oc, "scan", return_value=GOOD), mock.patch("builtins.print"):
            self.assertEqual(oc.main(["https://app.example.org"]), 0)
        low = {**GOOD, "score": 90, "grade": "A"}
        with mock.patch.object(oc, "scan", return_value=low), mock.patch("builtins.print"):
            self.assertEqual(oc.main(["https://app.example.org"]), 1)
        with mock.patch("builtins.print"):
            self.assertEqual(oc.main(["http://app.example.org"]), 2)

    def test_summary_lists_problems(self) -> None:
        text = oc.summary("h", oc.parse(GOOD), ["x"])
        self.assertIn("Problem: x", text)
        self.assertIn("Grade: **A+**", text)


if __name__ == "__main__":
    unittest.main()
