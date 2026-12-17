"""Unit tests for tool/check_repo_settings.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "check_repo_settings", ROOT / "tool/check_repo_settings.py"
)
assert _spec is not None and _spec.loader is not None
crs = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(crs)

TARGET = {
    "description": "d",
    "homepage": "https://h",
    "topics": ["a", "b"],
    "flags": {"has_wiki": True, "allow_rebase_merge": False},
    "rulesets": ["main"],
    "milestones": ["0.2"],
    "discussion_categories": ["General"],
    "min_pinned_issues": 1,
}
LIVE = {
    "description": "d",
    "homepage": "https://h",
    "topics": ["a", "b", "c"],
    "flags": {"has_wiki": True, "allow_rebase_merge": False, "private": False},
    "rulesets": ["main", "other"],
    "milestones": ["0.2", "0.3"],
    "discussion_categories": ["General", "Ideas"],
    "pinned_issues": 2,
}


class CompareTest(unittest.TestCase):
    def test_match_with_extra_live_values(self) -> None:
        self.assertEqual(crs.compare(TARGET, LIVE), [])

    def test_every_kind_of_difference(self) -> None:
        live = {
            "description": "other",
            "homepage": "https://h",
            "topics": ["a"],
            "flags": {"has_wiki": False, "allow_rebase_merge": True},
            "rulesets": [],
            "milestones": [],
            "discussion_categories": [],
            "pinned_issues": 0,
        }
        found = crs.compare(TARGET, live)
        self.assertEqual(len(found), 8)
        self.assertTrue(any(line.startswith("description:") for line in found))
        self.assertIn("topics missing: b", found)
        self.assertIn("rulesets missing: main", found)
        self.assertIn("milestones missing: 0.2", found)
        self.assertIn("discussion categories missing: General", found)
        self.assertTrue(any(line.startswith("pinned tickets:") for line in found))
        self.assertTrue(any(line.startswith("allow_rebase_merge:") for line in found))

    def test_keys_that_are_missing_are_not_checked(self) -> None:
        self.assertEqual(crs.compare({}, {}), [])


class ValidateTest(unittest.TestCase):
    def test_committed_target_is_valid(self) -> None:
        target = json.loads((ROOT / ".github/repo-settings.json").read_text(encoding="utf-8"))
        self.assertEqual(crs.validate_target(target), [])

    def test_unknown_key_and_wrong_types(self) -> None:
        found = crs.validate_target({"topic": [], "topics": "x", "flags": []})
        self.assertEqual(len(found), 3)


class FetchTest(unittest.TestCase):
    def test_maps_api_answers(self) -> None:
        def run(args: list[str]):
            if args[1] == "repos/o/n":
                return {
                    "description": "d", "homepage": "h", "topics": ["t"],
                    "has_wiki": True, "default_branch": "main",
                }
            if args[1] == "repos/o/n/rulesets":
                return [{"name": "main"}]
            return {"data": {"repository": {
                "milestones": {"nodes": [{"title": "0.2"}]},
                "discussionCategories": {"nodes": [{"name": "General"}]},
                "pinnedIssues": {"totalCount": 3},
            }}}

        live = crs.fetch_live("o/n", run)
        self.assertEqual(live["flags"], {"has_wiki": True})
        self.assertEqual(live["rulesets"], ["main"])
        self.assertEqual(live["milestones"], ["0.2"])
        self.assertEqual(live["discussion_categories"], ["General"])
        self.assertEqual(live["pinned_issues"], 3)

    def test_summary_handles_missing_docstring(self):
        self.assertEqual(crs.summary(None), "")
        self.assertEqual(crs.summary("one\n\ntwo"), "one")



class HiddenFlagsTest(unittest.TestCase):
    def test_flags_hidden_from_the_token_are_not_compared(self) -> None:
        target = {"flags": {"allow_merge_commit": True, "has_wiki": True}}
        live = {"flags": {"has_wiki": True}}
        self.assertEqual(crs.compare(target, live), [])
        self.assertEqual(crs.live_hidden(target, live), ["allow_merge_commit"])



class MainHiddenTest(unittest.TestCase):
    def test_live_match_reports_hidden_flags(self) -> None:
        import copy
        import io
        from contextlib import redirect_stdout
        from unittest import mock

        target = json.loads(
            (ROOT / ".github/repo-settings.json").read_text(encoding="utf-8")
        )
        live = copy.deepcopy(target)
        hidden = sorted(target["flags"])[0]
        del live["flags"][hidden]
        live["pinned_issues"] = target.get("min_pinned_issues", 0)
        out = io.StringIO()
        with mock.patch.object(crs, "fetch_live", return_value=live):
            with redirect_stdout(out):
                code = crs.main(["--repo", "o/n"])
        self.assertEqual(code, 0)
        self.assertIn("Not readable with this token", out.getvalue())
        self.assertIn(hidden, out.getvalue())
