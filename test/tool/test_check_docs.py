"""Unit tests for tool/check_docs.py and the file scan of tool/check_mermaid.py.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


cd = _load("check_docs", "tool/check_docs.py")
cm = _load("check_mermaid", "tool/check_mermaid.py")


def _write(root: Path, rel: str, text: str) -> None:
    path = root / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _good_tree(root: Path) -> None:
    _write(root, "README.md", "# T\n\n[Docs](docs/de/README.md)\n")
    _write(root, "docs/SOURCE.md", "# Source\n\n## Part A\n")
    _write(root, "docs/de/README.md", "# De\n\n[A](a.md), [B](b.md)\n")
    _write(root, "docs/en/README.md", "# En\n\n[A](a.md), [B](b.md)\n")
    _write(root, "docs/de/a.md", "# A\n")
    _write(root, "docs/en/a.md", "# A\n")
    # English companion of a German source document: no partner needed.
    _write(root, "docs/en/b.md", "# B\n\nSee [Source](../SOURCE.md#part-a).\n")
    _write(root, "docs/de/b.md", "# B\n")


class SlugTest(unittest.TestCase):
    def test_github_rules(self) -> None:
        self.assertEqual(
            cd.slug("Teil A: Bauen lassen auf GitHub, ohne Installation"),
            "teil-a-bauen-lassen-auf-github-ohne-installation",
        )
        self.assertEqual(cd.slug("Übersicht: Was kostet das?"), "übersicht-was-kostet-das")
        self.assertEqual(cd.slug("1. Vorbereitung"), "1-vorbereitung")
        self.assertEqual(cd.slug("Use `foo` and [bar](x)"), "use-foo-and-bar")

    def test_duplicate_headings_get_a_suffix(self) -> None:
        self.assertEqual(cd.anchors("# A\n\n## A\n\n## A\n"), {"a", "a-1", "a-2"})

    def test_headings_in_code_fences_do_not_count(self) -> None:
        self.assertEqual(cd.anchors("# Real\n\n```\n# comment\n```\n"), {"real"})


class CheckTest(unittest.TestCase):
    def run_check(self, mutate=None) -> list[str]:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _good_tree(root)
            if mutate:
                mutate(root)
            return cd.check(root)

    def test_clean_tree(self) -> None:
        self.assertEqual(self.run_check(), [])

    def test_broken_file_link(self) -> None:
        found = self.run_check(lambda r: _write(r, "docs/de/a.md", "# A\n\n[x](missing.md)\n"))
        self.assertEqual(found, ["docs/de/a.md: broken link: missing.md"])

    def test_broken_anchor(self) -> None:
        found = self.run_check(
            lambda r: _write(r, "docs/de/a.md", "# A\n\n[x](../SOURCE.md#part-z)\n")
        )
        self.assertEqual(found, ["docs/de/a.md: anchor not found: ../SOURCE.md#part-z"])

    def test_anchor_inside_the_same_file(self) -> None:
        found = self.run_check(lambda r: _write(r, "docs/de/a.md", "# A\n\n[x](#a) [y](#b)\n"))
        self.assertEqual(found, ["docs/de/a.md: anchor not found: #b"])

    def test_external_and_code_links_are_ignored(self) -> None:
        text = "# A\n\n[x](https://example.org/nope)\n\n`[y](nope.md)`\n\n```\n[z](nope.md)\n```\n"
        self.assertEqual(self.run_check(lambda r: _write(r, "docs/de/a.md", text)), [])

    def test_link_leaving_the_repository(self) -> None:
        found = self.run_check(
            lambda r: _write(r, "docs/de/a.md", "# A\n\n[x](../../../outside.md)\n")
        )
        self.assertEqual(len(found), 1)
        self.assertIn("leaves the repository", found[0])

    def test_page_not_in_the_index(self) -> None:
        def mutate(root: Path) -> None:
            _write(root, "docs/de/c.md", "# C\n")
            _write(root, "docs/en/c.md", "# C\n")

        self.assertEqual(
            sorted(self.run_check(mutate)),
            [
                "docs/de/c.md: not linked from docs/de/README.md",
                "docs/en/c.md: not linked from docs/en/README.md",
            ],
        )

    def test_page_without_partner_and_companion(self) -> None:
        def mutate(root: Path) -> None:
            _write(root, "docs/de/README.md", "# De\n\n[A](a.md), [B](b.md), [D](d.md)\n")
            _write(root, "docs/de/d.md", "# D\n")

        found = self.run_check(mutate)
        self.assertEqual(len(found), 1)
        self.assertIn("docs/de/d.md: no page of that name in docs/en", found[0])

    def test_stub_is_not_a_page_and_needs_a_target(self) -> None:
        stub = "# Verschoben / Moved\n\nSee [a](a.md).\n"
        self.assertEqual(self.run_check(lambda r: _write(r, "docs/de/old.md", stub)), [])
        bad = "# Verschoben / Moved\n\nSee [a](gone.md).\n"
        found = self.run_check(lambda r: _write(r, "docs/de/old.md", bad))
        self.assertIn("docs/de/old.md: broken link: gone.md", found)
        self.assertIn("docs/de/old.md: stub target is missing: gone.md", found)

    def test_repository_documentation_is_clean(self) -> None:
        self.assertEqual(cd.check(ROOT), [])


class MermaidScanTest(unittest.TestCase):
    def test_counts_fences_per_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write(root, "README.md", "# T\n\n```mermaid\nflowchart LR\n A-->B\n```\n")
            _write(root, "docs/x.md", "```mermaid\nA\n```\n\ntext\n\n```mermaid\nB\n```\n")
            _write(root, "docs/y.md", "```python\nprint(1)\n```\n")
            found = {p.relative_to(root).as_posix(): n for p, n in cm.diagram_files(root).items()}
            self.assertEqual(found, {"README.md": 1, "docs/x.md": 2})

    def test_repository_has_diagrams(self) -> None:
        self.assertGreater(sum(cm.diagram_files(ROOT).values()), 0)


if __name__ == "__main__":
    unittest.main()
