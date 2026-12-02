#!/usr/bin/env python3
"""Fit curated captures into the pixel sizes the stores ask for.

    python3 tool/screenshots/store_formats.py CAPTURES OUT

CAPTURES is the capture tree (<platform>/<surface>__<state>__<theme>__<lang>.png),
OUT receives <format id>/<surface>-<theme>-<lang>.png for every curated capture of
the platform a format uses. Needs ImageMagick (`magick`, or `convert`).
Sizes and the rule behind each one: store_formats.json (mode copy keeps the capture as it is).
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import shots  # noqa: E402


def magick() -> str:
    for name in ("magick", "convert"):
        found = shutil.which(name)
        if found:
            return found
    raise SystemExit("ImageMagick (magick) not found")


def render(binary: str, source: Path, target: Path, width: int, height: int) -> None:
    """Fit inside width x height; the margin gets the colour of the top-left pixel."""
    corner = subprocess.run(
        [binary, str(source), "-format", "%[pixel:p{0,0}]", "info:"], capture_output=True, text=True, check=True
    ).stdout.strip()
    subprocess.run(
        [binary, str(source), "-alpha", "remove", "-alpha", "off", "-resize", f"{width}x{height}",
         "-background", corner, "-gravity", "center", "-extent", f"{width}x{height}", str(target)],
        check=True,
    )


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    captures, out = Path(argv[0]), Path(argv[1])
    inventory = shots.load_inventory()
    formats = json.loads((HERE / "store_formats.json").read_text(encoding="utf-8"))["formats"]
    binary = magick()
    made = 0
    for fmt in formats:
        for rel in shots.curated(inventory):
            entry = shots.parse(rel)
            source = captures / rel
            if entry is None or entry["platform"] != fmt["source"] or not source.is_file():
                continue
            target = out / fmt["id"] / f"{entry['surface']}-{entry['theme']}-{entry['lang']}.png"
            target.parent.mkdir(parents=True, exist_ok=True)
            if fmt.get("mode") == "copy":
                shutil.copyfile(source, target)
            else:
                render(binary, source, target, fmt["width"], fmt["height"])
            made += 1
    print(f"{made} store images in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
