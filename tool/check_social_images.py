#!/usr/bin/env python3
"""Check the web share images against tool/media/social_images.json.

Checks:
  - web/social/ holds exactly the images the spec lists (one Open Graph and one
    Twitter image per page and language), each a PNG with the spec size;
  - every page listed in the spec carries og:image (+ type, width, height, alt)
    and twitter:card summary_large_image + twitter:image (+ alt), with absolute
    URLs on the spec host that point to those files;
  - the start page's structured data uses the same image as og:image;
  - pages with an English version link both languages with hreflang;
  - no text on any image looks like a version number.

The file list mirrors buildJobs() in tool/media/jobs.mjs.

Usage: python3 tool/check_social_images.py   (exit 1 on any finding)
"""

from __future__ import annotations

import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = ROOT / "tool/media/social_images.json"
VERSION_RE = re.compile(r"\bv?\d+\.\d+(\.\d+)?\b")
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def image_file(kind: str, key: str, lang: str) -> str:
    return f"{kind}-{key}-{lang}.png"


def image_url(spec: dict, kind: str, key: str, lang: str) -> str:
    base = spec["baseUrl"].rstrip("/")
    folder = re.sub(r"^web/?", "", spec["outDir"])
    return f"{base}/{folder}/{image_file(kind, key, lang)}"


def expected_images(spec: dict) -> dict[str, tuple[int, int]]:
    """File name -> (width, height) for every image the generator renders."""
    result: dict[str, tuple[int, int]] = {}
    for page in spec["pages"]:
        for lang in page["html"]:
            for kind, size in spec["sizes"].items():
                result[image_file(kind, page["key"], lang)] = (size["width"], size["height"])
    return result


def image_texts(spec: dict) -> list[str]:
    """Every text the generator can put on an image."""
    texts = [spec["platforms"], "LINEFM", "RADIO", "LINEFM Radio", *spec["claim"].values()]
    for page in spec["pages"]:
        if page["label"]:
            texts.extend(page["label"].values())
    return texts


def version_texts(texts: list[str]) -> list[str]:
    return [t for t in texts if VERSION_RE.search(t)]


def png_size(data: bytes) -> tuple[int, int] | None:
    if len(data) < 24 or not data.startswith(PNG_SIGNATURE) or data[12:16] != b"IHDR":
        return None
    return int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")


class _HeadParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.meta: dict[str, str] = {}
        self.hreflang: dict[str, str] = {}
        self._json = False
        self.json_ld: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        a = {k: v or "" for k, v in attrs}
        if tag == "meta":
            name = a.get("property") or a.get("name")
            if name and name not in self.meta:
                self.meta[name] = a.get("content", "")
        elif tag == "link" and a.get("rel") == "alternate" and "hreflang" in a:
            self.hreflang[a["hreflang"]] = a.get("href", "")
        elif tag == "script" and a.get("type") == "application/ld+json":
            self._json = True

    def handle_endtag(self, tag: str) -> None:
        if tag == "script":
            self._json = False

    def handle_data(self, data: str) -> None:
        if self._json:
            self.json_ld.append(data)


def parse_head(html: str) -> _HeadParser:
    parser = _HeadParser()
    parser.feed(html)
    return parser


def _json_ld_images(parser: _HeadParser) -> list[str]:
    images: list[str] = []
    for block in parser.json_ld:
        text = block.strip()
        if not text:
            continue
        stack: list[object] = [json.loads(text)]
        while stack:
            node = stack.pop()
            if isinstance(node, dict):
                if isinstance(node.get("image"), str):
                    images.append(node["image"])
                stack.extend(node.values())
            elif isinstance(node, list):
                stack.extend(node)
    return images


def page_findings(spec: dict, page: dict, lang: str, html: str) -> list[str]:
    """Findings for the meta tags of one page in one language."""
    where = page["html"][lang]
    head = parse_head(html)
    meta = head.meta
    found: list[str] = []
    og_size = spec["sizes"]["og"]
    want = {
        "og:image": image_url(spec, "og", page["key"], lang),
        "og:image:type": "image/png",
        "og:image:width": str(og_size["width"]),
        "og:image:height": str(og_size["height"]),
        "twitter:card": "summary_large_image",
        "twitter:image": image_url(spec, "twitter", page["key"], lang),
    }
    for name, value in want.items():
        if meta.get(name) != value:
            found.append(f"{where}: {name} is {meta.get(name)!r}, expected {value!r}")
    for name in ("og:image:alt", "twitter:image:alt"):
        if not meta.get(name, "").strip():
            found.append(f"{where}: {name} missing")
    for image in _json_ld_images(head):
        if image.startswith(spec["baseUrl"]) and image != want["og:image"]:
            found.append(f"{where}: structured data image {image} differs from og:image")
    if len(page["html"]) > 1:
        for other in page["html"]:
            if other not in head.hreflang:
                found.append(f"{where}: hreflang {other} missing")
    return found


def findings(root: Path = ROOT) -> list[str]:
    spec = json.loads((root / "tool/media/social_images.json").read_text(encoding="utf-8"))
    result = [f"version-like text on an image: {t!r}" for t in version_texts(image_texts(spec))]
    folder = root / spec["outDir"]
    expected = expected_images(spec)
    present = {p.name for p in folder.glob("*.png")} if folder.is_dir() else set()
    for name in sorted(set(expected) - present):
        result.append(f"{spec['outDir']}/{name}: missing (run tool/media/generate.mjs)")
    for name in sorted(present - set(expected)):
        result.append(f"{spec['outDir']}/{name}: not in tool/media/social_images.json")
    for name in sorted(set(expected) & present):
        size = png_size((folder / name).read_bytes()[:24])
        if size != expected[name]:
            result.append(f"{spec['outDir']}/{name}: size {size}, expected {expected[name]}")
    for page in spec["pages"]:
        for lang, rel in page["html"].items():
            html = (root / rel).read_text(encoding="utf-8")
            result.extend(page_findings(spec, page, lang, html))
    return result


def main() -> int:
    found = findings()
    for line in found:
        print(line)
    if found:
        print(f"{len(found)} finding(s) in the web share images.")
        return 1
    print("Web share images and meta tags are consistent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
