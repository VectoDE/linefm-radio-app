#!/usr/bin/env python3
"""Adds one release to CHANGELOG.md, built from the notes of that release.

Used by release.yml after the release notes are written, and by hand to
backfill earlier releases (`gh release view <tag> --json body,publishedAt`).

The German user section of the notes ("### Release notes (German)") becomes
the entry. A release without one (the first releases, before that section
existed) falls back to the feat, fix, perf and security titles of its
"### Changes" list, and to a plain sentence when there are none.

Usage:
  python3 tool/release/changelog.py --version 0.1.11 --date 2026-12-01
      --body-file notes.md --changelog CHANGELOG.md [--out new-changelog.md]

An entry for a version that is already in the file is left alone, so a re-run
changes nothing. Standard library only.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

NOTHING = "Keine für Nutzer sichtbaren Änderungen."

# Heading of the release notes -> heading of the changelog (Keep a Changelog).
GERMAN_HEADINGS = {
    "Neu": "Hinzugefügt",
    "Verbessert": "Geändert",
    "Behoben": "Behoben",
    "Sicherheit": "Sicherheit",
}
TYPE_HEADINGS = {
    "feat": "Hinzugefügt",
    "perf": "Geändert",
    "fix": "Behoben",
    "security": "Sicherheit",
}
ORDER = ("Hinzugefügt", "Geändert", "Behoben", "Sicherheit")
TITLE_RE = re.compile(r"^(?P<type>[a-z]+)(\([^)]*\))?!?: (?P<text>.+)$")


def _block(body: str, heading: str) -> list[str]:
    """Lines between `### <heading>` and the next `### ` heading."""
    lines = body.replace("\r\n", "\n").split("\n")
    out: list[str] = []
    inside = False
    for line in lines:
        if line.startswith("### "):
            if inside:
                break
            inside = line[4:].strip().startswith(heading)
            continue
        if inside:
            out.append(line)
    return out


def _german(body: str) -> dict[str, list[str]] | None:
    block = _block(body, "Release notes (German)")
    groups: dict[str, list[str]] = {}
    current = None
    for line in block:
        if line.startswith("#### "):
            current = GERMAN_HEADINGS.get(line[5:].strip())
            continue
        if line.startswith("- ") and current:
            groups.setdefault(current, []).append(line[2:].strip())
    return groups or None


def _from_titles(body: str) -> dict[str, list[str]]:
    groups: dict[str, list[str]] = {}
    for line in _block(body, "Changes"):
        if not line.startswith("- "):
            continue
        title = line[2:].strip()
        if title.startswith(("fixup!", "Merge ")):
            continue
        m = TITLE_RE.match(title)
        heading = TYPE_HEADINGS.get(m.group("type")) if m else None
        if heading and m:
            groups.setdefault(heading, []).append(m.group("text"))
    return groups


def render_section(version: str, date: str, body: str) -> str:
    groups = _german(body) or _from_titles(body)
    out = [f"## [{version}] - {date}", ""]
    if not groups:
        out += [NOTHING, ""]
    for heading in ORDER:
        if groups.get(heading):
            out += [f"### {heading}", ""]
            out += [f"- {item}" for item in groups[heading]]
            out.append("")
    return "\n".join(out)


def add_section(changelog: str, version: str, section: str) -> str:
    """Insert `section` above the newest released entry (below [Unreleased])."""
    text = changelog.replace("\r\n", "\n")
    if re.search(rf"^## \[{re.escape(version)}\]", text, re.M):
        return text
    headings = list(re.finditer(r"^## \[(?P<v>[^\]]+)\]", text, re.M))
    released = [h for h in headings if h.group("v").lower() != "unreleased"]
    if released:
        at = released[0].start()
        return text[:at] + section + "\n" + text[at:]
    return text.rstrip("\n") + "\n\n" + section


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n")[0])
    parser.add_argument("--version", required=True)
    parser.add_argument("--date", required=True, help="YYYY-MM-DD")
    parser.add_argument("--body-file", required=True)
    parser.add_argument("--changelog", required=True)
    parser.add_argument("--out", help="write here instead of in place")
    args = parser.parse_args(argv)
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
        parser.error("--date must be YYYY-MM-DD")
    body = Path(args.body_file).read_text(encoding="utf-8")
    path = Path(args.changelog)
    updated = add_section(
        path.read_text(encoding="utf-8"), args.version,
        render_section(args.version, args.date, body))
    Path(args.out or path).write_text(updated, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
