"""Unit tests for tool/check_readme_fresh.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import datetime
import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "check_readme_fresh", ROOT / "tool/check_readme_fresh.py")
assert _spec is not None and _spec.loader is not None
crf = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(crf)

TODAY = datetime.date(2026, 11, 30)
BADGE = "[![Release](https://img.shields.io/github/v/release/o/r?include_prereleases&sort=semver)](x)"
CI = "[![CI](https://github.com/o/r/actions/workflows/ci.yml/badge.svg?branch=main)](x)"

DE = f"""# T

{BADGE}
{CI}
<img src="docs/shot.png" alt="a" width="270">

Stand: 30. November 2026. Siehe [Doku](docs/a.md#anker) und [Web](https://example.org/x).

```
[kein Link](missing.md)
```
"""
EN = DE.replace("Stand: 30. November 2026", "As of 30 November 2026")
CHANGELOG = "# Changelog\n\n## [Unreleased]\n\n## [0.1.2] - 2026-11-30\n\n## [0.1.1] - 2026-11-29\n"


class CheckTest(unittest.TestCase):
    def run_check(self, de: str = DE, en: str = EN, changelog: str = CHANGELOG,
                  today: datetime.date = TODAY, workflows=("ci.yml",), files=("docs/a.md", "docs/shot.png")):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "README.md").write_text(de, encoding="utf-8")
            (root / "README.en.md").write_text(en, encoding="utf-8")
            (root / "CHANGELOG.md").write_text(changelog, encoding="utf-8")
            for w in workflows:
                (root / ".github/workflows").mkdir(parents=True, exist_ok=True)
                (root / ".github/workflows" / w).write_text("name: x\n", encoding="utf-8")
            for f in files:
                (root / f).parent.mkdir(parents=True, exist_ok=True)
                (root / f).write_text("x", encoding="utf-8")
            return crf.check(root, today)

    def test_clean(self) -> None:
        self.assertEqual(self.run_check(), [])

    def test_missing_release_badge(self) -> None:
        out = self.run_check(de=DE.replace(BADGE, ""))
        self.assertEqual(len(out), 1)
        self.assertIn("README.md: release badge", out[0])

    def test_release_badge_needs_prereleases(self) -> None:
        out = self.run_check(en=EN.replace("?include_prereleases&sort=semver", ""))
        self.assertTrue(any("README.en.md: release badge" in f for f in out))

    def test_badge_for_missing_workflow(self) -> None:
        out = self.run_check(workflows=())
        self.assertEqual(len(out), 2)
        self.assertTrue(all("does not exist" in f for f in out))

    def test_badge_sets_must_match(self) -> None:
        out = self.run_check(en=EN.replace(CI, ""))
        self.assertTrue(any("differ" in f for f in out))

    def test_missing_screenshot(self) -> None:
        out = self.run_check(files=("docs/a.md",))
        self.assertEqual(sum("docs/shot.png" in f for f in out), 2)

    def test_missing_link_target_and_anchor_ignored(self) -> None:
        out = self.run_check(files=("docs/shot.png",))
        self.assertEqual(sum("docs/a.md" in f for f in out), 2)

    def test_code_block_links_ignored(self) -> None:
        self.assertFalse(any("missing.md" in f for f in self.run_check()))

    def test_stand_older_than_release(self) -> None:
        old = "Stand: 22. November 2026"
        out = self.run_check(de=DE.replace("Stand: 30. November 2026", old))
        self.assertTrue(any("older than the newest release" in f for f in out))
        self.assertTrue(any("Stand dates differ" in f for f in out))

    def test_stand_in_the_future(self) -> None:
        out = self.run_check(today=datetime.date(2026, 11, 29), changelog="# C\n")
        self.assertEqual(sum("in the future" in f for f in out), 2)

    def test_stand_missing(self) -> None:
        out = self.run_check(de=DE.replace("Stand: 30. November 2026", "Stand heute"))
        self.assertTrue(any("no 'Stand'" in f for f in out))

    def test_stale_phrase_only_with_a_release(self) -> None:
        stale = DE + "\nEs gibt aber noch kein Release.\n"
        self.assertTrue(any("noch kein Release" in f for f in self.run_check(de=stale)))
        self.assertEqual(self.run_check(de=stale, changelog="# C\n## [Unreleased]\n"), [])

    def test_missing_readme(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = crf.check(Path(tmp), TODAY)
        self.assertEqual(sum("file is missing" in f for f in out), 2)

    def test_parse_helpers(self) -> None:
        self.assertEqual(crf.parse_stand("As of 3 March 2026", "en"), datetime.date(2026, 3, 3))
        self.assertEqual(crf.parse_stand("Stand: 1. März 2026", "de"), datetime.date(2026, 3, 1))
        self.assertIsNone(crf.parse_stand("nothing", "de"))
        self.assertEqual(crf.newest_release_date(CHANGELOG), datetime.date(2026, 11, 30))
        self.assertIsNone(crf.newest_release_date("# C\n"))

    def test_real_repository_is_current(self) -> None:
        self.assertEqual(crf.check(ROOT, datetime.date.today()), [])


if __name__ == "__main__":
    unittest.main()
