#!/usr/bin/env python3
"""Keep the Trustpilot badge of the READMEs in sync with config/trustpilot.yaml.

The badge sits between two marker lines in README.md and README.en.md:

    <!-- trustpilot:start -->
    [![Trustpilot](...)](<profileUrl>)
    <!-- trustpilot:end -->

With a profileUrl in config/trustpilot.yaml the badge links to that profile.
Without the file, with an empty file or with an empty profileUrl, nothing
stands between the markers. The badge is static (no score is claimed).

Usage:
  python3 tool/trustpilot_readme.py           check, exit 1 when out of sync
  python3 tool/trustpilot_readme.py --write   rewrite the READMEs
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = "config/trustpilot.yaml"
START = "<!-- trustpilot:start -->"
END = "<!-- trustpilot:end -->"
PROFILE = re.compile(r"^https://(?:www|de)\.trustpilot\.com/review/[A-Za-z0-9.-]+/?$")
# README file -> label of the badge in that language.
READMES = {"README.md": "Bewertungen", "README.en.md": "Reviews"}
KEY = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*):[ \t]*(.*?)[ \t]*$")


class ConfigError(Exception):
    """The config file holds a profile URL that is not a Trustpilot profile."""


def profile_url(text: str) -> str:
    """profileUrl of a flat YAML text; empty string when off (missing, empty)."""
    for line in text.splitlines():
        match = KEY.match(line)
        if not match or match.group(1) != "profileUrl":
            continue
        value = match.group(2)
        if value[:1] in "\"'" and value[-1:] == value[:1] and len(value) >= 2:
            value = value[1:-1]
        elif "#" in value:
            value = value.split("#", 1)[0].strip()
        if value and not PROFILE.match(value):
            raise ConfigError(f"profileUrl is not a Trustpilot profile: {value}")
        return value
    return ""


def load_profile(root: Path = ROOT) -> str:
    path = root / CONFIG
    return profile_url(path.read_text(encoding="utf-8")) if path.is_file() else ""


def badge(url: str, label: str) -> str:
    image = f"https://img.shields.io/badge/Trustpilot-{label}-00b67a?logo=trustpilot&logoColor=white"
    return f"[![Trustpilot]({image})]({url})"


def render(text: str, url: str, label: str) -> str | None:
    """README text with the marker block set for url; None without markers."""
    start = text.find(START)
    end = text.find(END)
    if start < 0 or end < start:
        return None
    body = f"\n{badge(url, label)}\n" if url else "\n"
    return text[: start + len(START)] + body + text[end:]


def check(root: Path = ROOT, write: bool = False) -> list[str]:
    """Findings (empty = in sync). With write=True the READMEs are rewritten."""
    try:
        url = load_profile(root)
    except ConfigError as error:
        return [f"{CONFIG}: {error}"]
    findings: list[str] = []
    for name, label in READMES.items():
        path = root / name
        text = path.read_text(encoding="utf-8")
        wanted = render(text.replace("\r\n", "\n"), url, label)
        if wanted is None:
            findings.append(f"{name}: markers {START} and {END} are missing")
        elif wanted != text.replace("\r\n", "\n"):
            if write:
                path.write_text(wanted, encoding="utf-8", newline="\n")
            else:
                state = "has the badge for the profile" if url else "must hold no badge"
                findings.append(f"{name}: out of sync with {CONFIG}, it {state} "
                                "(run python3 tool/trustpilot_readme.py --write)")
    return findings


def main(argv: list[str]) -> int:
    findings = check(write="--write" in argv)
    for finding in findings:
        print(f"trustpilot_readme: {finding}", file=sys.stderr)
    if not findings:
        print("README Trustpilot badge is in sync with the config.")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
