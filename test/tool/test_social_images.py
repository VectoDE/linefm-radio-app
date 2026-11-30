"""Unit tests for tool/check_social_images.py and the web share image spec.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_social_images", ROOT / "tool/check_social_images.py")
assert _spec is not None and _spec.loader is not None
csi = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(csi)

SPEC = json.loads((ROOT / "tool/media/social_images.json").read_text(encoding="utf-8"))


def _png(width: int, height: int) -> bytes:
    return csi.PNG_SIGNATURE + b"\x00\x00\x00\x0dIHDR" + width.to_bytes(4, "big") + height.to_bytes(4, "big")


class SpecTest(unittest.TestCase):
    def test_sizes(self) -> None:
        self.assertEqual(SPEC["sizes"]["og"], {"width": 1200, "height": 630})
        self.assertEqual(SPEC["sizes"]["twitter"], {"width": 1200, "height": 600})

    def test_claims(self) -> None:
        self.assertEqual(SPEC["claim"]["de"], "Sechs Sender. Ein Tipp. Jeder Bildschirm.")
        self.assertEqual(SPEC["claim"]["en"], "Six stations. One tap. Every screen.")

    def test_file_list(self) -> None:
        files = csi.expected_images(SPEC)
        # Start page (German only) plus five pages in two languages, two formats each.
        self.assertEqual(len(files), 22)
        self.assertEqual(files["og-start-de.png"], (1200, 630))
        self.assertEqual(files["twitter-privacy-en.png"], (1200, 600))
        self.assertNotIn("og-start-en.png", files)

    def test_url(self) -> None:
        self.assertEqual(
            csi.image_url(SPEC, "og", "support", "en"),
            "https://app.linefm.de/social/og-support-en.png",
        )

    def test_no_version_text(self) -> None:
        self.assertEqual(csi.version_texts(csi.image_texts(SPEC)), [])

    def test_version_text_is_found(self) -> None:
        self.assertEqual(csi.version_texts(["Release 1.2.3", "v0.9", "Six stations."]), ["Release 1.2.3", "v0.9"])


class PngTest(unittest.TestCase):
    def test_size(self) -> None:
        self.assertEqual(csi.png_size(_png(1200, 630)), (1200, 630))

    def test_not_png(self) -> None:
        self.assertIsNone(csi.png_size(b"GIF89a" + bytes(30)))


class PageTest(unittest.TestCase):
    page = {"key": "privacy", "html": {"de": "p/de.html", "en": "p/en.html"}, "label": {"de": "D", "en": "P"}}

    def _html(self, og: str, tw: str, hreflang: bool = True) -> str:
        links = (
            '<link rel="alternate" hreflang="de" href="x"><link rel="alternate" hreflang="en" href="y">'
            if hreflang
            else ""
        )
        return (
            f'<head>{links}<meta property="og:image" content="{og}">'
            '<meta property="og:image:type" content="image/png">'
            '<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">'
            '<meta property="og:image:alt" content="a"><meta name="twitter:card" content="summary_large_image">'
            f'<meta name="twitter:image" content="{tw}"><meta name="twitter:image:alt" content="a"></head>'
        )

    def test_good_page(self) -> None:
        html = self._html(
            "https://app.linefm.de/social/og-privacy-en.png",
            "https://app.linefm.de/social/twitter-privacy-en.png",
        )
        self.assertEqual(csi.page_findings(SPEC, self.page, "en", html), [])

    def test_wrong_image_and_missing_hreflang(self) -> None:
        html = self._html("https://app.linefm.de/icons/og-image.png", "https://app.linefm.de/social/twitter-privacy-en.png", False)
        found = csi.page_findings(SPEC, self.page, "en", html)
        self.assertTrue(any("og:image is" in f for f in found))
        self.assertTrue(any("hreflang de missing" in f for f in found))

    def test_structured_data_must_match(self) -> None:
        html = self._html(
            "https://app.linefm.de/social/og-privacy-en.png",
            "https://app.linefm.de/social/twitter-privacy-en.png",
        ).replace("</head>", '<script type="application/ld+json">{"image": "https://app.linefm.de/icons/x.png"}</script></head>')
        found = csi.page_findings(SPEC, self.page, "en", html)
        self.assertTrue(any("structured data" in f for f in found))


class RepositoryTest(unittest.TestCase):
    def test_repository_is_consistent(self) -> None:
        self.assertEqual(csi.findings(ROOT), [])


if __name__ == "__main__":
    unittest.main()
