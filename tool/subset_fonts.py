"""Builds the shipped Poppins files as subsets of the upstream fonts.

    python3 tool/subset_fonts.py           write assets/fonts/Poppins-*.ttf
    python3 tool/subset_fonts.py --check   exit 1 if the shipped files differ

The upstream files (tool/fonts/source/, not part of the app) carry about
90 Devanagari characters with their shaping tables. The app texts are
German and English only, so the subset keeps every character of the
source except the Devanagari blocks, with all layout features and names.
Characters outside the subset (titles from the stream, for example) fall
back to the system fonts, on the web to the self-hosted Noto fallback.

Needs fontTools, pinned with its hash in tool/fonts/requirements.txt
(build time only, never part of the app). Output is deterministic: the
head timestamp of the source is kept.
"""

from __future__ import annotations

import argparse
import importlib
import io
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tool" / "fonts" / "source"
TARGET = ROOT / "assets" / "fonts"
FONTS = ("Poppins-Regular.ttf", "Poppins-SemiBold.ttf")

# Devanagari, Devanagari Extended, Vedic Extensions.
DROPPED = ((0x0900, 0x097F), (0xA8E0, 0xA8FF), (0x1CD0, 0x1CFF))


def kept(codepoint: int) -> bool:
    """True if [codepoint] stays in the subset."""
    return not any(lo <= codepoint <= hi for lo, hi in DROPPED)


def subset(source: Path) -> bytes:
    """Subset of [source] as TTF bytes."""
    # Imported at run time: fontTools is only installed where fonts are built.
    ft_subset: Any = importlib.import_module("fontTools.subset")
    tt_lib: Any = importlib.import_module("fontTools.ttLib")

    font: Any = tt_lib.TTFont(str(source), recalcTimestamp=False)
    cmap: dict[int, str] = font.getBestCmap() or {}
    unicodes = sorted(c for c in cmap if kept(c))
    options: Any = ft_subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.notdef_outline = True
    options.glyph_names = False
    subsetter = ft_subset.Subsetter(options=options)
    subsetter.populate(unicodes=unicodes)
    subsetter.subset(font)
    out = io.BytesIO()
    font.save(out)
    return out.getvalue()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Builds the shipped Poppins subsets.")
    parser.add_argument("--check", action="store_true", help="compare instead of writing")
    args = parser.parse_args(argv)
    stale: list[str] = []
    for name in FONTS:
        data = subset(SOURCE / name)
        target = TARGET / name
        if args.check:
            if not target.is_file() or target.read_bytes() != data:
                stale.append(name)
        else:
            target.write_bytes(data)
            src = (SOURCE / name).stat().st_size
            print(f"{name}: {src} -> {len(data)} bytes")
    if stale:
        print(
            "Font subsets are stale, run python3 tool/subset_fonts.py: " + ", ".join(stale),
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
