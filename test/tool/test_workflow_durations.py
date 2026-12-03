"""Unit tests for tool/ci/workflow_durations.py.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import io
import json
import runpy
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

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

    def test_median_ignores_none(self):
        self.assertEqual(wd.median([None, 2.0, 4.0]), 3.0)
        self.assertIsNone(wd.median([None]))
        self.assertIsNone(wd.median([]))

    def test_summarize_handles_missing_steps_and_unfinished_jobs(self):
        runs = [_run(1, "push", "main", 10)]
        job = {"name": "test", "started_at": "2026-12-01T10:00:00Z",
               "completed_at": None, "steps": None}
        s = wd.summarize(runs, {1: [job]})
        self.assertIsNone(s["CI"]["main"]["jobs"]["test"]["median"])
        self.assertEqual(s["CI"]["main"]["jobs"]["test"]["slowest"], [])
        # A run without any job entry still counts.
        s = wd.summarize(runs, {})
        self.assertEqual(s["CI"]["main"]["count"], 1)
        self.assertEqual(s["CI"]["main"]["jobs"], {})

    def test_markdown_skips_missing_kind_and_prints_pr(self):
        s = wd.summarize([_run(3, "pull_request", "f", 5)], {3: [_job(4, 3)]})
        md = wd.markdown(s)
        self.assertNotIn("(main)", md)
        self.assertIn("| CI (pr) | 1 | (whole run) | 5.0 min | |", md)
        self.assertIn("| | | test | 4.0 min | flutter test 3.0 min |", md)
        self.assertEqual(len(wd.markdown({}).splitlines()), 2)


class GhJsonTest(unittest.TestCase):
    def test_gh_json_parses_cli_output(self):
        done = subprocess.CompletedProcess([], 0, stdout='{"a": 1}', stderr="")
        with mock.patch.object(wd.subprocess, "run", return_value=done) as run:
            self.assertEqual(wd.gh_json("repos/x/y"), {"a": 1})
        self.assertEqual(run.call_args.args[0], ["gh", "api", "repos/x/y"])


class MainTest(unittest.TestCase):
    def fake_gh(self, path):
        if path.endswith("/actions/workflows?per_page=100"):
            return {"workflows": [{"id": 1, "name": "CI"},
                                  {"id": 2, "name": "Other"}]}
        if "/actions/workflows/1/runs" in path:
            if "event=push" in path:
                return {"workflow_runs": [_run(10, "push", "main", 10),
                                          _run(11, "push", "feature", 3)]}
            return {"workflow_runs": [_run(12, "pull_request", "f", 5)]}
        if "/actions/runs/" in path:
            return {"jobs": [_job(8, 6)]}
        raise AssertionError(path)

    def run_main(self, argv):
        buf = io.StringIO()
        with mock.patch.object(wd, "gh_json", side_effect=self.fake_gh), redirect_stdout(buf):
            code = wd.main(argv)
        return code, buf.getvalue()

    def test_main_prints_table_for_selected_workflow(self):
        code, out = self.run_main(["--workflow", "CI", "--runs", "5"])
        self.assertEqual(code, 0)
        self.assertIn("| CI (main) | 1 |", out)
        self.assertIn("| CI (pr) | 1 |", out)

    def test_main_writes_json_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "out.json"
            code, _ = self.run_main(["--workflow", "CI", "--json", str(target)])
            data = json.loads(target.read_text(encoding="utf-8"))
        self.assertEqual(code, 0)
        self.assertEqual(data["CI"]["main"]["count"], 1)

    def test_main_without_filter_visits_every_workflow(self):
        calls = []

        def gh(path):
            calls.append(path)
            return self.fake_gh(path) if "workflows/2" not in path else {}

        buf = io.StringIO()
        with mock.patch.object(wd, "gh_json", side_effect=gh), redirect_stdout(buf):
            self.assertEqual(wd.main([]), 0)
        self.assertTrue(any("workflows/2/runs" in c for c in calls))

    def test_script_entry_point_exits_with_main_status(self):
        done = subprocess.CompletedProcess([], 0, stdout='{"workflows": []}', stderr="")
        with mock.patch.object(subprocess, "run", return_value=done),                 mock.patch.object(sys, "argv", ["workflow_durations.py"]),                 redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(ROOT / "tool/ci/workflow_durations.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
