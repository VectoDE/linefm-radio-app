"""Unit tests for tool/trustpilot_readme.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("trustpilot_readme", ROOT / "tool/trustpilot_readme.py")
assert _spec is not None and _spec.loader is not None
tr = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tr)

URL = "https://www.trustpilot.com/review/linefm.de"
README = f"# T\n\n[![a](b)](c)\n{tr.START}\n{tr.END}\n\ntext\n"


class ProfileUrlTest(unittest.TestCase):
    def test_off_without_value(self) -> None:
        for text in ("", "# only comments\n", 'profileUrl: ""\n', "profileUrl:\n"):
            self.assertEqual(tr.profile_url(text), "", text)

    def test_reads_the_profile(self) -> None:
        self.assertEqual(tr.profile_url(f'# c\nprofileUrl: "{URL}"\n'), URL)
        self.assertEqual(tr.profile_url(f"profileUrl: {URL}  # note\n"), URL)

    def test_rejects_other_urls(self) -> None:
        for bad in ("http://www.trustpilot.com/review/x", "https://example.org/review/x",
                    "https://www.trustpilot.com/", "https://evil.example/?https://www.trustpilot.com/review/x"):
            with self.assertRaises(tr.ConfigError, msg=bad):
                tr.profile_url(f'profileUrl: "{bad}"\n')


class RenderTest(unittest.TestCase):
    def test_badge_between_the_markers(self) -> None:
        out = tr.render(README, URL, "Reviews")
        assert out is not None
        self.assertIn(f"{tr.START}\n[![Trustpilot](", out)
        self.assertIn(f"]({URL})\n{tr.END}", out)
        self.assertIn("Trustpilot-Reviews-", out)
        self.assertTrue(out.startswith(README[: README.index(tr.START)]))
        self.assertTrue(out.endswith("\ntext\n"))

    def test_no_url_removes_the_badge_again(self) -> None:
        on = tr.render(README, URL, "Reviews")
        assert on is not None
        self.assertEqual(tr.render(on, "", "Reviews"), README)

    def test_idempotent(self) -> None:
        once = tr.render(README, URL, "Reviews")
        assert once is not None
        self.assertEqual(tr.render(once, URL, "Reviews"), once)

    def test_without_markers(self) -> None:
        self.assertIsNone(tr.render("# T\n", URL, "Reviews"))


class CheckTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        (self.tmp / "config").mkdir()
        for name in tr.READMES:
            (self.tmp / name).write_text(README, encoding="utf-8")

    def config(self, text: str) -> None:
        (self.tmp / tr.CONFIG).write_text(text, encoding="utf-8")

    def test_no_config_file_means_no_badge(self) -> None:
        self.assertEqual(tr.check(self.tmp), [])

    def test_empty_config_file_means_no_badge(self) -> None:
        self.config("")
        self.assertEqual(tr.check(self.tmp), [])

    def test_configured_but_readme_without_badge_is_a_finding(self) -> None:
        self.config(f'profileUrl: "{URL}"\n')
        findings = tr.check(self.tmp)
        self.assertEqual(len(findings), 2)
        self.assertIn("out of sync", findings[0])

    def test_write_then_clean_then_removed_again(self) -> None:
        self.config(f'profileUrl: "{URL}"\n')
        self.assertEqual(tr.check(self.tmp, write=True), [])
        self.assertEqual(tr.check(self.tmp), [])
        de = (self.tmp / "README.md").read_text(encoding="utf-8")
        en = (self.tmp / "README.en.md").read_text(encoding="utf-8")
        self.assertIn("Trustpilot-Bewertungen-", de)
        self.assertIn("Trustpilot-Reviews-", en)
        self.config("")
        self.assertEqual(len(tr.check(self.tmp)), 2)
        self.assertEqual(tr.check(self.tmp, write=True), [])
        self.assertEqual((self.tmp / "README.md").read_text(encoding="utf-8"), README)

    def test_badge_without_a_config_is_a_finding(self) -> None:
        (self.tmp / "README.md").write_text(tr.render(README, URL, "Bewertungen") or "", encoding="utf-8")
        self.assertEqual(len(tr.check(self.tmp)), 1)

    def test_missing_markers_are_a_finding(self) -> None:
        (self.tmp / "README.md").write_text("# T\n", encoding="utf-8")
        self.assertIn("markers", tr.check(self.tmp)[0])

    def test_invalid_profile_is_a_finding(self) -> None:
        self.config('profileUrl: "https://example.org/x"\n')
        self.assertIn("not a Trustpilot profile", tr.check(self.tmp)[0])


class RepositoryTest(unittest.TestCase):
    def test_repository_is_in_sync(self) -> None:
        result = subprocess.run([sys.executable, str(ROOT / "tool/trustpilot_readme.py")],
                                capture_output=True, text=True, check=False)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
