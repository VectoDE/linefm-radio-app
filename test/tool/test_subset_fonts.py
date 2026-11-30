"""Tests for tool/subset_fonts.py."""

import importlib.util
import unittest
from pathlib import Path

_SPEC = importlib.util.spec_from_file_location(
    "subset_fonts", Path(__file__).resolve().parents[2] / "tool" / "subset_fonts.py"
)
assert _SPEC is not None and _SPEC.loader is not None
subset_fonts = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(subset_fonts)

HAS_FONTTOOLS = importlib.util.find_spec("fontTools") is not None


class SubsetFontsTest(unittest.TestCase):
    def test_keeps_latin_and_drops_devanagari(self) -> None:
        for cp in (0x41, 0xE4, 0xDF, 0x20AC, 0x2665, 0x1EA0):
            self.assertTrue(subset_fonts.kept(cp), hex(cp))
        for cp in (0x0900, 0x0915, 0x097F, 0xA8E0, 0x1CD0):
            self.assertFalse(subset_fonts.kept(cp), hex(cp))

    def test_sources_exist_for_every_shipped_font(self) -> None:
        for name in subset_fonts.FONTS:
            self.assertTrue((subset_fonts.SOURCE / name).is_file(), name)
            self.assertTrue((subset_fonts.TARGET / name).is_file(), name)

    @unittest.skipUnless(HAS_FONTTOOLS, "fontTools not installed")
    def test_shipped_subsets_are_current(self) -> None:
        self.assertEqual(subset_fonts.main(["--check"]), 0)


if __name__ == "__main__":
    unittest.main()
