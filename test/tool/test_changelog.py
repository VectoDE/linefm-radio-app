"""Unit tests for tool/release/changelog.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("changelog", ROOT / "tool/release/changelog.py")
assert _spec is not None and _spec.loader is not None
cl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cl)

GERMAN = """LINEFM Radio 0.1.7.

### Release notes (German)

#### Neu

- Die Rechtsseiten liegen unter /legal-notice/.

#### Behoben

- Der Wecker klingelt wieder.

### Changes

- feat(web): ignored because the German section wins
"""

OLD = """### Changes

- fixup! feat(web): x
- Merge pull request from a/b
- feat(credits): name the developer
- ci: faster
- fix(wiki): keep link syntax
"""

NONE = """### Release notes (German)

Keine für Nutzer sichtbaren Änderungen.

### Changes

- ci: faster
"""

CHANGELOG = """# Changelog

Intro.

## [Unreleased]

Nothing yet.

## [0.1.0] - 2026-11-29

### Hinzugefügt

- First.
"""


class RenderTest(unittest.TestCase):
    def test_german_section_wins_and_maps_headings(self) -> None:
        out = cl.render_section("0.1.7", "2026-11-30", GERMAN)
        self.assertTrue(out.startswith("## [0.1.7] - 2026-11-30\n"))
        self.assertIn("### Hinzugefügt\n\n- Die Rechtsseiten liegen unter /legal-notice/.", out)
        self.assertIn("### Behoben\n\n- Der Wecker klingelt wieder.", out)
        self.assertNotIn("ignored", out)

    def test_falls_back_to_user_visible_titles(self) -> None:
        out = cl.render_section("0.1.4", "2026-11-30", OLD)
        self.assertIn("- name the developer", out)
        self.assertIn("- keep link syntax", out)
        self.assertNotIn("faster", out)
        self.assertNotIn("fixup", out)
        self.assertNotIn("Merge", out)

    def test_nothing_visible(self) -> None:
        for body in (NONE, "", "no sections at all"):
            self.assertIn(cl.NOTHING, cl.render_section("0.1.9", "2026-11-30", body))

    def test_crlf_body(self) -> None:
        out = cl.render_section("0.1.7", "2026-11-30", GERMAN.replace("\n", "\r\n"))
        self.assertIn("- Der Wecker klingelt wieder.", out)


class AddTest(unittest.TestCase):
    def test_inserted_below_unreleased_above_older_release(self) -> None:
        section = cl.render_section("0.1.1", "2026-11-30", NONE)
        out = cl.add_section(CHANGELOG, "0.1.1", section)
        self.assertLess(out.index("## [Unreleased]"), out.index("## [0.1.1]"))
        self.assertLess(out.index("## [0.1.1]"), out.index("## [0.1.0]"))

    def test_second_run_changes_nothing(self) -> None:
        section = cl.render_section("0.1.1", "2026-11-30", NONE)
        once = cl.add_section(CHANGELOG, "0.1.1", section)
        self.assertEqual(cl.add_section(once, "0.1.1", section), once)

    def test_newest_first(self) -> None:
        once = cl.add_section(CHANGELOG, "0.1.1", cl.render_section("0.1.1", "2026-11-30", NONE))
        twice = cl.add_section(once, "0.1.2", cl.render_section("0.1.2", "2026-12-01", NONE))
        self.assertLess(twice.index("## [0.1.2]"), twice.index("## [0.1.1]"))

    def test_no_released_entry_yet(self) -> None:
        out = cl.add_section("# Changelog\n\n## [Unreleased]\n", "0.1.0", "## [0.1.0] - 2026-11-29\n")
        self.assertTrue(out.rstrip().endswith("## [0.1.0] - 2026-11-29"))


class CliTest(unittest.TestCase):
    def test_in_place_and_out(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            body = Path(tmp) / "notes.md"
            log = Path(tmp) / "CHANGELOG.md"
            out = Path(tmp) / "new.md"
            body.write_text(GERMAN, encoding="utf-8")
            log.write_text(CHANGELOG, encoding="utf-8")
            args = ["--version", "0.1.7", "--date", "2026-11-30",
                    "--body-file", str(body), "--changelog", str(log)]
            self.assertEqual(cl.main(args + ["--out", str(out)]), 0)
            self.assertEqual(log.read_text(encoding="utf-8"), CHANGELOG)
            self.assertIn("## [0.1.7] - 2026-11-30", out.read_text(encoding="utf-8"))
            self.assertEqual(cl.main(args), 0)
            self.assertIn("## [0.1.7]", log.read_text(encoding="utf-8"))

    def test_bad_date(self) -> None:
        with self.assertRaises(SystemExit):
            cl.main(["--version", "1", "--date", "30.11.2026", "--body-file", "x", "--changelog", "y"])


if __name__ == "__main__":
    unittest.main()
