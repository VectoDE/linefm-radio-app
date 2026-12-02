#!/usr/bin/env python3
"""Screenshot inventory, gallery and curated set (standard library only).

Captures live in one folder tree, one file per combination:

    <root>/<platform>/<surface>__<state>__<theme>__<lang>.png

`inventory.json` next to this file lists what should exist. Capture jobs of the
different platforms only have to put their PNGs into that tree; everything else
(coverage report, gallery, curated set) works from the files found.

Commands
    coverage ROOT [--markdown FILE]   expected versus found captures, per platform
    gallery  ROOT                     write ROOT/index.html and ROOT/manifest.json
    curate   ROOT OUT                 copy the curated captures (inventory "curated")
                                      to OUT/<platform>-<surface>-<theme>-<lang>.png
"""

from __future__ import annotations

import argparse
import html
import json
import shutil
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
INVENTORY = HERE / "inventory.json"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def load_inventory(path: Path = INVENTORY) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def file_name(surface: str, state: str, theme: str, lang: str) -> str:
    return f"{surface}__{state}__{theme}__{lang}.png"


def combinations(inventory: dict, platform: str, surface: dict):
    """Every (state, theme, lang) the inventory expects for one surface."""
    spec = inventory["platforms"][platform]
    themes = surface.get("themes") or spec.get("themes") or inventory["themes"]
    langs = surface.get("languages") or spec.get("languages") or inventory["languages"]
    for state in surface["states"]:
        for theme in themes:
            for lang in langs:
                yield state, theme, lang


def expected(inventory: dict) -> list[str]:
    """Relative POSIX paths of all expected captures."""
    paths: list[str] = []
    for platform, spec in inventory["platforms"].items():
        for surface in spec["surfaces"]:
            for state, theme, lang in combinations(inventory, platform, surface):
                paths.append(f"{platform}/{file_name(surface['id'], state, theme, lang)}")
    return paths


def parse(rel: str) -> dict | None:
    """Split a relative path into its parts, or None if it does not follow the scheme."""
    parts = rel.split("/")
    if len(parts) != 2 or not parts[1].endswith(".png"):
        return None
    fields = parts[1][: -len(".png")].split("__")
    if len(fields) != 4 or not all(fields):
        return None
    surface, state, theme, lang = fields
    return {"path": rel, "platform": parts[0], "surface": surface, "state": state, "theme": theme, "lang": lang}


def png_size(path: Path) -> tuple[int, int] | None:
    """Width and height from the IHDR chunk, or None if the file is not a PNG."""
    with path.open("rb") as handle:
        head = handle.read(24)
    if len(head) < 24 or head[:8] != PNG_SIGNATURE or head[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", head[16:24])


def scan(root: Path) -> list[dict]:
    """All captures under root that follow the naming scheme, sorted."""
    entries = []
    for path in sorted(root.glob("*/*.png")):
        rel = path.relative_to(root).as_posix()
        entry = parse(rel)
        size = png_size(path)
        if entry is None or size is None:
            continue
        entry["width"], entry["height"] = size
        entries.append(entry)
    return entries


def coverage(inventory: dict, root: Path) -> dict:
    """Per platform: expected, found, missing, plus files outside the inventory."""
    want = set(expected(inventory))
    have = {e["path"] for e in scan(root)}
    report: dict = {"platforms": {}, "unexpected": sorted(have - want)}
    for platform, spec in inventory["platforms"].items():
        mine = {p for p in want if p.startswith(platform + "/")}
        report["platforms"][platform] = {
            "label": spec["label"],
            "expected": len(mine),
            "found": len(mine & have),
            "missing": sorted(mine - have),
        }
    report["expected"] = len(want)
    report["found"] = len(want & have)
    return report


def coverage_markdown(report: dict) -> str:
    lines = [
        "### Screenshot coverage",
        "",
        f"{report['found']} of {report['expected']} expected captures exist.",
        "",
        "| Platform | Found | Expected |",
        "|---|---|---|",
    ]
    for data in report["platforms"].values():
        lines.append(f"| {data['label']} | {data['found']} | {data['expected']} |")
    if report["unexpected"]:
        lines += ["", "Not in the inventory: " + ", ".join(f"`{p}`" for p in report["unexpected"])]
    return "\n".join(lines) + "\n"


PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>LINEFM Radio screenshots</title>
<meta name="description" content="The newest screenshots of every screen of LINEFM Radio, per platform, language and theme. Replaced on every merge.">
<meta name="robots" content="noindex">
<link rel="stylesheet" href="gallery.css">
</head>
<body>
<main>
<h1>LINEFM Radio screenshots</h1>
<p class="lead">The newest captures of every screen. Each deploy replaces the whole set.</p>
<form aria-label="Filter" onsubmit="return false">
__FILTERS__
</form>
<p id="count" role="status" aria-live="polite"></p>
<ul id="grid">
__ITEMS__
</ul>
<p class="empty" id="none" hidden>No screenshot matches these filters.</p>
</main>
<script src="gallery.js" defer></script>
</body>
</html>
"""

FILTER_LABELS = {"platform": "Platform", "lang": "Language", "theme": "Theme", "state": "State"}


def render_gallery(entries: list[dict], inventory: dict) -> str:
    labels = {key: spec["label"] for key, spec in inventory["platforms"].items()}
    filters = []
    for key in ("platform", "lang", "theme", "state"):
        values = sorted({e[key] for e in entries})
        options = ['<option value="">All</option>'] + [
            f'<option value="{html.escape(v)}">{html.escape(labels.get(v, v) if key == "platform" else v)}</option>'
            for v in values
        ]
        filters.append(
            f'<label>{FILTER_LABELS[key]}<select id="f-{key}">{"".join(options)}</select></label>'
        )
    items = []
    for e in entries:
        platform = labels.get(e["platform"], e["platform"])
        alt = f"{platform}: {e['surface']}, {e['state']}, {e['theme']} theme, language {e['lang']}"
        items.append(
            f'<li data-platform="{html.escape(e["platform"])}" data-lang="{html.escape(e["lang"])}" '
            f'data-theme="{html.escape(e["theme"])}" data-state="{html.escape(e["state"])}">'
            f'<figure><a href="{html.escape(e["path"])}"><img src="{html.escape(e["path"])}" alt="{html.escape(alt)}" '
            f'width="{e["width"]}" height="{e["height"]}" loading="lazy" decoding="async"></a>'
            f"<figcaption><b>{html.escape(platform)}</b> {html.escape(e['surface'])}, {html.escape(e['state'])}, "
            f"{html.escape(e['theme'])}, {html.escape(e['lang'])}</figcaption></figure></li>"
        )
    return PAGE.replace("__FILTERS__", "\n".join(filters)).replace("__ITEMS__", "\n".join(items))


def write_gallery(root: Path, inventory: dict) -> int:
    entries = scan(root)
    (root / "index.html").write_text(render_gallery(entries, inventory), encoding="utf-8")
    for asset in ("gallery.css", "gallery.js"):
        shutil.copyfile(HERE / asset, root / asset)
    (root / "manifest.json").write_text(json.dumps(entries, indent=2) + "\n", encoding="utf-8")
    return len(entries)


def curated(inventory: dict) -> list[str]:
    """Relative paths of the captures that go into the small curated set."""
    paths = []
    for platform, spec in inventory["platforms"].items():
        for surface in spec["surfaces"]:
            state = surface.get("curated")
            if not state:
                continue
            for s, theme, lang in combinations(inventory, platform, surface):
                if s == state:
                    paths.append(f"{platform}/{file_name(surface['id'], s, theme, lang)}")
    return paths


def curate(root: Path, out: Path, inventory: dict) -> list[str]:
    """Replace OUT by the curated captures that exist; returns the copied names."""
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    copied = []
    for rel in curated(inventory):
        source = root / rel
        if not source.is_file() or png_size(source) is None:
            continue
        entry = parse(rel)
        assert entry is not None
        name = f"{entry['platform']}-{entry['surface']}-{entry['theme']}-{entry['lang']}.png"
        shutil.copyfile(source, out / name)
        copied.append(name)
    return copied


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    cov = sub.add_parser("coverage")
    cov.add_argument("root", type=Path)
    cov.add_argument("--markdown", type=Path)
    gal = sub.add_parser("gallery")
    gal.add_argument("root", type=Path)
    cur = sub.add_parser("curate")
    cur.add_argument("root", type=Path)
    cur.add_argument("out", type=Path)
    args = parser.parse_args(argv)
    inventory = load_inventory()
    if args.command == "coverage":
        report = coverage(inventory, args.root)
        text = coverage_markdown(report)
        print(text)
        if args.markdown:
            args.markdown.write_text(text, encoding="utf-8")
    elif args.command == "gallery":
        count = write_gallery(args.root, inventory)
        print(f"{count} screenshots in {args.root / 'index.html'}")
    else:
        names = curate(args.root, args.out, inventory)
        print(f"{len(names)} curated screenshots in {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
