#!/usr/bin/env python3
"""Turn the PageSpeed reports of the competitor run into one comparison table.

Input: the *-gate.json files that `pagespeed_gate.mjs --report-only --name <site>`
writes into one folder. The site named "linefm" is the reference.

Output: a Markdown table (stdout, and the GitHub step summary when set) with one
row per site and the four categories for mobile and desktop. Exit code 1 when the
reference is missing, or when LINEFM is behind any competitor in any category.
That is the standing requirement "clearly better than comparable radio web
players".

Usage: python3 tool/perf/competitors_table.py tool/perf/out/competitors
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

REFERENCE = "linefm"
CATEGORIES = ("performance", "accessibility", "best-practices", "seo")
PROFILES = ("mobile", "desktop")


def load(folder: Path) -> dict[str, dict]:
    """Scores per site name: {name: {profile: {category: int | None}}}."""
    sites: dict[str, dict] = {}
    for path in sorted(folder.glob("*-gate.json")):
        name = path.name[: -len("-gate.json")]
        data = json.loads(path.read_text(encoding="utf-8"))
        sites[name] = data["scores"]
    return sites


def behind(sites: dict[str, dict]) -> list[str]:
    """Findings where the reference is below a competitor."""
    ref = sites[REFERENCE]
    findings: list[str] = []
    for name, scores in sorted(sites.items()):
        if name == REFERENCE:
            continue
        for profile in PROFILES:
            for category in CATEGORIES:
                ours = ref[profile][category]
                theirs = scores[profile][category]
                if ours is None or theirs is None:
                    continue
                if ours < theirs:
                    findings.append(f"{category} {profile}: {REFERENCE} {ours} < {name} {theirs}")
    return findings


def table(sites: dict[str, dict]) -> str:
    head = ["Site"] + [f"{p[:3]} {c}" for p in PROFILES for c in CATEGORIES]
    lines = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    ordered = [REFERENCE] + [n for n in sorted(sites) if n != REFERENCE]
    for name in ordered:
        cells = [
            "n/a" if sites[name][p][c] is None else str(sites[name][p][c])
            for p in PROFILES
            for c in CATEGORIES
        ]
        label = f"**{name}**" if name == REFERENCE else name
        lines.append("| " + " | ".join([label] + cells) + " |")
    return "\n".join(lines)


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    sites = load(Path(argv[1]))
    if REFERENCE not in sites:
        print(f"::error::no {REFERENCE}-gate.json in {argv[1]}")
        return 1
    findings = behind(sites)
    out = ["### Competitor comparison (PageSpeed Insights)", "", table(sites), ""]
    out += [f"- Behind: {f}" for f in findings] or [
        "LINEFM is level with or ahead of every competitor in every category."
    ]
    text = "\n".join(out) + "\n"
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(text)
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
