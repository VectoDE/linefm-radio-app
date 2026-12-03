"""Unit tests for tool/ci/workflow_durations.py.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_SPEC = importlib.util.spec_from_file_location(
    "workflow_durations", ROOT / "tool/ci/workflow_durations.py")
assert _SPEC is not None and _SPEC.loader is not None
wd = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(wd)


def _run(rid, event, branch, minutes):
    return {"id": rid, "name": "CI", "event": event, "head_branch": branch,
            "run_started_at": "2026-12-01T10:00:00Z",
            "updated_at": f"2026-12-01T10:{minutes:02d}:00Z"}


def _job(minutes, step_minutes):
    return {"name": "test", "started_at": "2026-12-01T10:00:00Z",
            "completed_at": f"2026-12-01T10:{minutes:02d}:00Z",
            "steps": [{"name": "flutter test",
                       "started_at": "2026-12-01T10:00:00Z",
                       "completed_at":
                           f"2026-12-01T10:{step_minutes:02d}:00Z"}]}


class WorkflowDurationsTest(unittest.TestCase):
    def test_seconds(self):
        self.assertEqual(wd.seconds("2026-12-01T10:00:00Z",
                                    "2026-12-01T10:01:30Z"), 90)
        self.assertIsNone(wd.seconds(None, "2026-12-01T10:00:00Z"))

    def test_kind(self):
        self.assertEqual(wd.kind({"event": "push", "head_branch": "main"}),
                         "main")
        self.assertEqual(wd.kind({"event": "pull_request"}), "pr")
        self.assertIsNone(wd.kind({"event": "push", "head_branch": "x"}))
        self.assertIsNone(wd.kind({"event": "schedule"}))

    def test_summarize_and_markdown(self):
        runs = [_run(1, "push", "main", 10), _run(2, "push", "main", 20),
                _run(3, "pull_request", "f", 5), _run(4, "push", "x", 1)]
        jobs = {1: [_job(8, 6)], 2: [_job(12, 10)], 3: [_job(4, 3)]}
        s = wd.summarize(runs, jobs)
        self.assertEqual(s["CI"]["main"]["count"], 2)
        self.assertEqual(s["CI"]["main"]["median"], 900)
        self.assertEqual(s["CI"]["main"]["jobs"]["test"]["median"], 600)
        self.assertEqual(s["CI"]["main"]["jobs"]["test"]["slowest"],
                         [("flutter test", 480)])
        self.assertEqual(s["CI"]["pr"]["count"], 1)
        md = wd.markdown(s)
        self.assertIn("| CI (main) | 2 | (whole run) | 15.0 min | |", md)
        self.assertIn("flutter test 8.0 min", md)

    def test_fmt(self):
        self.assertEqual(wd.fmt(None), "-")
        self.assertEqual(wd.fmt(42), "42 s")
        self.assertEqual(wd.fmt(120), "2.0 min")


if __name__ == "__main__":
    unittest.main()
