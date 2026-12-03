"""Unit tests for tool/docs_site/hooks.py (standard library only)."""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("docs_hooks", ROOT / "tool/docs_site/hooks.py")
assert _spec is not None and _spec.loader is not None
hooks = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(hooks)


class RewriteTest(unittest.TestCase):
    def test_link_outside_docs_goes_to_github(self):
        out = hooks.rewrite("[r](../../README.md#x)", "de/faq.md")
        self.assertEqual(out, f"[r]({hooks.REPO}/blob/main/README.md#x)")

    def test_directory_becomes_tree(self):
        out = hooks.rewrite("[c](../config/)", "BUILD.md")
        self.assertEqual(out, f"[c]({hooks.REPO}/tree/main/config)")

    def test_directory_inside_docs_becomes_tree(self):
        out = hooks.rewrite("[e](../assets/device-tests/)", "en/device-tests.md")
        self.assertEqual(out, f"[e]({hooks.REPO}/tree/main/docs/assets/device-tests)")

    def test_links_inside_docs_stay(self):
        text = "[a](../SETUP.md) [b](faq.md) [c](https://x.y) [d](#top)"
        self.assertEqual(hooks.rewrite(text, "de/faq.md"), text)


if __name__ == "__main__":
    unittest.main()
