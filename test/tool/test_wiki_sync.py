"""Unit tests for tool/wiki_sync.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("wiki_sync", ROOT / "tool/wiki_sync.py")
assert _spec is not None and _spec.loader is not None
ws = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ws)

RULES = [
    {"glob": "docs/de/*.md", "prefix": "DE-", "group": "Deutsch", "index": "Start"},
    {"glob": "docs/draft/*.md", "exclude": "not public yet"},
    {"glob": "docs/*.md", "prefix": "Doku-", "group": "Docs"},
]


class GlobTest(unittest.TestCase):
    def test_star_stays_in_one_folder(self) -> None:
        rx = ws.glob_regex("docs/*.md")
        self.assertTrue(rx.fullmatch("docs/a.md"))
        self.assertFalse(rx.fullmatch("docs/de/a.md"))

    def test_double_star_crosses_folders(self) -> None:
        self.assertTrue(ws.glob_regex("docs/**/*.md").fullmatch("docs/de/a.md"))


class ClassifyTest(unittest.TestCase):
    def test_maps_names_and_exclusions(self) -> None:
        pages, excluded, problems = ws.classify(
            ["docs/de/README.md", "docs/de/a.md", "docs/draft/x.md", "docs/B.md"], RULES
        )
        self.assertEqual(problems, [])
        self.assertEqual(pages["docs/de/README.md"][0], "DE-Start")
        self.assertEqual(pages["docs/de/a.md"][0], "DE-a")
        self.assertEqual(pages["docs/B.md"][0], "Doku-B")
        self.assertEqual(excluded, {"docs/draft/x.md": "not public yet"})

    def test_unmapped_file_is_reported(self) -> None:
        _, _, problems = ws.classify(["docs/new/x.md"], RULES)
        self.assertTrue(any("docs/new/x.md" in p and "not mapped" in p for p in problems))

    def test_ambiguous_file_is_reported(self) -> None:
        rules = [{"glob": "docs/*.md", "prefix": "A-", "group": "A"}] * 2
        _, _, problems = ws.classify(["docs/x.md"], rules)
        self.assertTrue(any("exactly one" in p for p in problems))

    def test_dead_rule_and_empty_reason_are_reported(self) -> None:
        rules = [{"glob": "docs/x/*.md", "exclude": " "}, {"glob": "docs/*.md", "prefix": "D-", "group": "G"}]
        _, _, problems = ws.classify(["docs/y.md"], rules)
        self.assertTrue(any("matches no file" in p for p in problems))
        rules = [{"glob": "docs/*.md", "exclude": " "}]
        _, _, problems = ws.classify(["docs/y.md"], rules)
        self.assertTrue(any("needs a reason" in p for p in problems))

    def test_duplicate_page_names_are_reported(self) -> None:
        rules = [{"glob": "docs/*.md", "prefix": "P-", "group": "G"}]
        _, _, problems = ws.classify(["docs/Ab.md", "docs/ab.md"], rules)
        self.assertTrue(any("already used" in p for p in problems))


class RewriteTest(unittest.TestCase):
    PAGES = {"docs/de/a.md": ("DE-a", "Deutsch"), "docs/b.md": ("Doku-b", "Docs")}
    TRACKED = {"docs/de/a.md", "docs/b.md", "README.md", "docs/img/x.png", "docs/img/y.txt"}

    def run_rewrite(self, text: str):
        unresolved: list[str] = []
        out = ws.rewrite(text, "docs/de/a.md", self.PAGES, self.TRACKED, unresolved)
        return out, unresolved

    def test_page_links_become_wiki_links_with_anchor(self) -> None:
        out, bad = self.run_rewrite("[x](../b.md#top)")
        self.assertEqual(out, "[x](Doku-b#top)\n")
        self.assertEqual(bad, [])

    def test_other_files_point_to_the_repository(self) -> None:
        out, _ = self.run_rewrite("[r](../../README.md) ![i](../img/x.png) [t](../img/y.txt)")
        self.assertIn(f"({ws.REPO_URL}/blob/main/README.md)", out)
        self.assertIn(f"({ws.REPO_URL}/raw/main/docs/img/x.png)", out)
        self.assertIn(f"({ws.REPO_URL}/blob/main/docs/img/y.txt)", out)

    def test_external_and_anchor_links_stay(self) -> None:
        text = "[a](https://example.org) [b](#here) [c](mailto:x@y.z)\n"
        out, bad = self.run_rewrite(text)
        self.assertEqual(out, text)
        self.assertEqual(bad, [])

    def test_unknown_target_is_collected(self) -> None:
        _, bad = self.run_rewrite("[x](missing.md)")
        self.assertEqual(bad, ["docs/de/a.md: missing.md"])

    def test_code_fences_are_untouched(self) -> None:
        text = "```\n[x](../b.md)\n```\n"
        out, _ = self.run_rewrite(text)
        self.assertEqual(out, text)


class BuildTest(unittest.TestCase):
    def test_builds_pages_home_and_sidebar(self) -> None:
        tracked = ["docs/de/a.md", "docs/b.md", "docs/draft/x.md"]
        link = {"docs/de/a.md": "../b.md", "docs/b.md": "b.md"}
        files, problems = ws.build(RULES, lambda p: f"# Title {p}\n[b]({link[p]})\n", tracked)
        self.assertEqual(problems, [])
        self.assertEqual(set(files), {"DE-a.md", "Doku-b.md", "Home.md", "_Sidebar.md"})
        self.assertIn("[Title docs/de/a.md](DE-a)", files["Home.md"])
        self.assertIn("[b](Doku-b)", files["DE-a.md"])
        self.assertIn("docs/de/a.md", files["DE-a.md"].splitlines()[0])


class MovedTest(unittest.TestCase):
    def test_stub_is_skipped_and_checked(self) -> None:
        tracked = ["docs/b.md", "docs/old.md"]
        text = {"docs/b.md": "# B\n", "docs/old.md": "Moved to [b.md](b.md).\n"}
        files, problems = ws.build(RULES[2:], text.__getitem__, tracked, {"docs/old.md": "docs/b.md"})
        self.assertEqual(problems, [])
        self.assertNotIn("Doku-old.md", files)

    def test_missing_target_and_link_are_reported(self) -> None:
        tracked = ["docs/b.md", "docs/old.md"]
        text = {"docs/b.md": "# B\n", "docs/old.md": "Moved.\n"}
        _, problems = ws.build(RULES, text.__getitem__, tracked,
                               {"docs/old.md": "docs/b.md", "docs/gone.md": "docs/new.md"})
        self.assertIn("moved docs/old.md: stub does not link to docs/b.md", problems)
        self.assertIn("moved docs/gone.md: stub file missing", problems)
        self.assertIn("moved docs/gone.md: target docs/new.md missing", problems)


class RepositoryTest(unittest.TestCase):
    def test_repository_mapping_is_complete(self) -> None:
        rules = ws.load_rules()
        _, problems = ws.build(rules, lambda p: (ROOT / p).read_text(encoding="utf-8"), ws.git_files(),
                               ws.load_moved())
        self.assertEqual(problems, [])


class InlineCodeTest(unittest.TestCase):
    def test_link_syntax_inside_inline_code_is_left_alone(self) -> None:
        unresolved: list[str] = []
        text = "Layer `SurfaceView[x](BLAST)` found.\n"
        out = ws.rewrite(text, "docs/A.md", {}, set(), unresolved)
        self.assertEqual(out, text)
        self.assertEqual(unresolved, [])


if __name__ == "__main__":
    unittest.main()
