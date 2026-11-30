"""Unit tests for tool/ci/check_pr_meta.py and tool/release/release_notes_de.py.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


meta = _load("check_pr_meta", "tool/ci/check_pr_meta.py")
notes = _load("release_notes_de", "tool/release/release_notes_de.py")

NOTE = "## Versionshinweis\n\nDie Senderliste lädt schneller.\n\n## Vorher / Nachher\n"


class TitleTest(unittest.TestCase):
    def test_valid_titles(self) -> None:
        for title in ("docs: fix typo", "ci(release)!: drop trigger", "chore(deps): bump x"):
            self.assertEqual(meta.findings(title, ""), [], title)

    def test_invalid_titles(self) -> None:
        for title in ("Fix things", "feature: x", "fix:x", "Fix(ui): x", ""):
            self.assertEqual(len(meta.findings(title, NOTE)), 1, title)

    def test_feat_and_fix_need_note(self) -> None:
        self.assertEqual(len(meta.findings("feat(ui): x", "")), 1)
        self.assertEqual(len(meta.findings("fix: x", "## Versionshinweis\n<!-- todo -->\n")), 1)
        self.assertEqual(meta.findings("fix: x", NOTE), [])
        self.assertEqual(meta.findings("perf: x", ""), [])


class NotesTest(unittest.TestCase):
    def test_sections_and_fallback(self) -> None:
        out = notes.render([
            {"number": 2, "title": "fix(player): stop stutter", "body": NOTE},
            {"number": 1, "title": "feat: sleep timer", "body": ""},
            {"number": 3, "title": "ci: faster", "body": NOTE},
        ])
        self.assertIn("#### Neu\n\n- sleep timer", out)
        self.assertIn("#### Behoben\n\n- Die Senderliste lädt schneller.", out)
        self.assertNotIn("faster", out)

    def test_nothing_visible(self) -> None:
        self.assertIn("Keine", notes.render([{"number": 1, "title": "docs: x", "body": ""}]))

    def test_previous_release_proposal_is_not_repeated(self) -> None:
        # The proposal merged right before the previous release is stamped one
        # second after that release's commit date, so a time filter still
        # returns it. Selecting by merge commit must not.
        prs = [
            {"number": 295, "title": "feat(web): move legal pages", "body": "",
             "mergeCommit": {"oid": "aaa"}},
            {"number": 301, "title": "fix(ui): spacing", "body": "",
             "mergeCommit": {"oid": "bbb"}},
        ]
        out = notes.render(prs, {"bbb"})
        self.assertIn("spacing", out)
        self.assertNotIn("legal pages", out)

    def test_range_without_visible_proposal(self) -> None:
        prs = [{"number": 295, "title": "feat: x", "body": "", "mergeCommit": {"oid": "aaa"}},
               {"number": 7, "title": "feat: y", "body": "", "mergeCommit": None}]
        self.assertIn("Keine", notes.render(prs, {"zzz"}))

    def test_shas_file_via_main(self) -> None:
        import contextlib
        import io
        import json
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            prs_file = Path(tmp) / "prs.json"
            shas_file = Path(tmp) / "shas.txt"
            prs_file.write_text(json.dumps([
                {"number": 1, "title": "feat: old", "body": "", "mergeCommit": {"oid": "a"}},
                {"number": 2, "title": "feat: new", "body": "", "mergeCommit": {"oid": "b"}},
            ]), encoding="utf-8")
            shas_file.write_text("b\n\n", encoding="utf-8")
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                code = notes.main(["x", str(prs_file), "--shas", str(shas_file)])
        self.assertEqual(code, 0)
        self.assertIn("new", buf.getvalue())
        self.assertNotIn("old", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
