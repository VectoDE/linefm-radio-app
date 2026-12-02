#!/usr/bin/env python3
"""Fit curated captures into the pixel sizes the stores ask for.

    python3 tool/screenshots/store_formats.py CAPTURES OUT

CAPTURES is the capture tree (<platform>/<surface>__<state>__<theme>__<lang>.png),
OUT receives <format id>/<surface>-<theme>-<lang>.png for every curated capture of
the platform a format uses. Needs ImageMagick (`magick`, or `convert`).
Sizes and the rule behind each one: store_formats.json (mode copy keeps the capture as it is, mode window puts it into a window frame).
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


def frame_window(binary: str, source: Path, target: Path, width: int, height: int, theme: str, title: str) -> None:
    """Window like a native one: title bar with buttons, rounded corners, soft shadow.

    The window is exactly width x height (the content is fitted below the bar, never
    cropped); the transparent margin around it holds the shadow. Flathub wants the
    window of the app with title bar and shadow, at most 1000x700 (2000x1400 HiDPI).
    """
    dark = theme == "dark"
    bar_h = round(height * 0.053)
    bar_bg, bar_fg, line = ("#303030", "#ffffff", "#1c1c1c") if dark else ("#ebebeb", "#2e3436", "#cdc7c2")
    radius = round(bar_h * 0.33)
    body_h = height - bar_h
    margin = round(width * 0.04)
    corner = subprocess.run(
        [binary, str(source), "-format", "%[pixel:p{0,0}]", "info:"], capture_output=True, text=True, check=True
    ).stdout.strip()
    cy, cr = bar_h // 2, round(bar_h * 0.22)
    button_fill = "#ffffff22" if dark else "#00000018"
    buttons: list[str] = []
    for i, glyph in enumerate(("min", "max", "close")):
        cx = width - round(bar_h * 0.8) * (3 - i)
        buttons += ["-fill", button_fill, "-stroke", "none", "-draw", f"circle {cx},{cy} {cx + cr},{cy}"]
        buttons += ["-fill", "none", "-stroke", bar_fg, "-strokewidth", str(max(2, bar_h // 18))]
        d = round(cr * 0.45)
        if glyph == "min":
            buttons += ["-draw", f"line {cx - d},{cy + d} {cx + d},{cy + d}"]
        elif glyph == "max":
            buttons += ["-draw", f"rectangle {cx - d},{cy - d} {cx + d},{cy + d}"]
        else:
            buttons += ["-draw", f"line {cx - d},{cy - d} {cx + d},{cy + d}", "-draw", f"line {cx - d},{cy + d} {cx + d},{cy - d}"]
    bar = [
        "(", "-size", f"{width}x{bar_h}", f"xc:{bar_bg}", "-stroke", line, "-strokewidth", "2",
        "-draw", f"line 0,{bar_h - 1} {width},{bar_h - 1}", *buttons, ")",
    ]
    body = [
        "(", str(source), "-alpha", "remove", "-alpha", "off", "-resize", f"{width}x{body_h}",
        "-background", corner, "-gravity", "center", "-extent", f"{width}x{body_h}", "+repage", ")",
    ]
    mask = [
        "(", "-size", f"{width}x{height}", "xc:black", "-fill", "white", "-draw",
        f"roundrectangle 0,0 {width - 1},{height - 1} {radius},{radius}", "-alpha", "off", ")",
    ]
    shadow = ["(", "+clone", "-background", "black", "-shadow", f"60x{round(margin * 0.5)}+0+{round(margin * 0.3)}", ")", "+swap"]
    command = [
        binary, *bar, *body, "-append", "+repage",
        *mask, "-compose", "DstIn", "-composite", "-compose", "Over",
        *shadow, "-background", "none", "-gravity", "center", "-layers", "merge", "+repage",
        "-gravity", "center", "-extent", f"{width + 2 * margin}x{height + 2 * margin}", "-depth", "8", str(target),
    ]
    subprocess.run(command, check=True)
    # Title in the middle of the bar; skipped when ImageMagick has no usable font.
    titled = subprocess.run(
        [binary, str(target), "-gravity", "North", "-fill", bar_fg, "-pointsize", str(round(bar_h * 0.4)),
         "-annotate", f"+0+{margin + round(bar_h * 0.1)}", title, str(target)],
        capture_output=True,
    )
    if titled.returncode != 0:
        print(f"note: no title text for {target.name} (no usable font)")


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
            elif fmt.get("mode") == "window":
                win = fmt["window"]
                frame_window(
                    binary, source, target, win["width"] * win["scale"], win["height"] * win["scale"],
                    entry["theme"], fmt.get("title", "LINEFM Radio"),
                )
            else:
                render(binary, source, target, fmt["width"], fmt["height"])
            made += 1
    print(f"{made} store images in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
