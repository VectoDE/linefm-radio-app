#!/usr/bin/env python3
"""Fail if README.md or README.en.md has gone stale.

Checks (offline, standard library only):
  badges    both READMEs carry the release badge (shields.io, pre-releases
            included, so the version is never typed by hand) and the same set
            of workflow badges
  workflows every workflow badge points to a workflow file that exists
  links     every relative link and image (markdown and <img>) points to a
            file or folder that exists; anchors are ignored
  stand     the "Stand" date (German) and "As of" date (English) are the same,
            not in the future and not older than the newest release date in
            CHANGELOG.md
  stale     no phrase that says "no release yet" while CHANGELOG.md lists one

Usage: python3 tool/check_readme_fresh.py   (exit 1 on any finding)
"""

from __future__ import annotations

import datetime
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
READMES = ("README.md", "README.en.md")

MONTHS_DE = ("Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August",
             "September", "Oktober", "November", "Dezember")
MONTHS_EN = ("January", "February", "March", "April", "May", "June", "July", "August",
             "September", "October", "November", "December")

RELEASE_BADGE = re.compile(
    r"img\.shields\.io/github/v/release/[^)\s]+\?[^)\s]*include_prereleases")
WORKFLOW_BADGE = re.compile(r"actions/workflows/([A-Za-z0-9_.-]+\.ya?ml)/badge\.svg")
LINK = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
IMG_SRC = re.compile(r"<img\b[^>]*\bsrc=\"([^\"]+)\"")
STAND_DE = re.compile(r"Stand: (\d{1,2})\. (" + "|".join(MONTHS_DE) + r") (\d{4})")
STAND_EN = re.compile(r"As of (\d{1,2}) (" + "|".join(MONTHS_EN) + r") (\d{4})")
RELEASE_HEADING = re.compile(r"^## \[(\d[^\]]*)\] - (\d{4}-\d{2}-\d{2})", re.M)
STALE_PHRASES = (
    "noch kein Release", "es gibt aber noch kein Release", "no release yet",
    "no release exists yet", "erst mit dem ersten Release",
    "only with the first release",
)


def _strip_code(text: str) -> str:
    """Drop fenced code blocks, so example links in them are not checked."""
    return re.sub(r"```.*?```", "", text, flags=re.S)


def parse_stand(text: str, lang: str) -> datetime.date | None:
    m = (STAND_DE if lang == "de" else STAND_EN).search(text)
    if not m:
        return None
    months = MONTHS_DE if lang == "de" else MONTHS_EN
    return datetime.date(int(m.group(3)), months.index(m.group(2)) + 1, int(m.group(1)))


def newest_release_date(changelog: str) -> datetime.date | None:
    dates = [datetime.date.fromisoformat(d) for _, d in RELEASE_HEADING.findall(changelog)]
    return max(dates) if dates else None


def relative_targets(text: str) -> list[str]:
    out = []
    for target in LINK.findall(_strip_code(text)) + IMG_SRC.findall(text):
        if re.match(r"^(https?:|mailto:|#|data:)", target):
            continue
        out.append(target.split("#", 1)[0].split("?", 1)[0])
    return [t for t in out if t]


def check(root: Path, today: datetime.date) -> list[str]:
    found: list[str] = []
    texts: dict[str, str] = {}
    for name in READMES:
        path = root / name
        if not path.is_file():
            found.append(f"{name}: file is missing")
            continue
        texts[name] = path.read_text(encoding="utf-8")
    changelog_path = root / "CHANGELOG.md"
    changelog = changelog_path.read_text(encoding="utf-8") if changelog_path.is_file() else ""
    newest = newest_release_date(changelog)

    badge_sets = {}
    for name, text in texts.items():
        if not RELEASE_BADGE.search(text):
            found.append(f"{name}: release badge (shields.io github/v/release with "
                         "include_prereleases) is missing")
        badges = set(WORKFLOW_BADGE.findall(text))
        badge_sets[name] = badges
        for workflow in sorted(badges):
            if not (root / ".github" / "workflows" / workflow).is_file():
                found.append(f"{name}: badge for .github/workflows/{workflow}, "
                             "but that workflow does not exist")
        for target in relative_targets(text):
            if not (root / target).exists():
                found.append(f"{name}: relative link or image target {target} does not exist")
        for phrase in STALE_PHRASES:
            if newest and phrase.lower() in text.lower():
                found.append(f"{name}: says '{phrase}', but CHANGELOG.md lists a release")

    if len(badge_sets) == 2 and badge_sets[READMES[0]] != badge_sets[READMES[1]]:
        diff = sorted(badge_sets[READMES[0]] ^ badge_sets[READMES[1]])
        found.append("workflow badges differ between README.md and README.en.md: "
                     + ", ".join(diff))

    stands = {}
    for name, lang in (("README.md", "de"), ("README.en.md", "en")):
        if name not in texts:
            continue
        date = parse_stand(texts[name], lang)
        if date is None:
            found.append(f"{name}: no 'Stand' / 'As of' date found")
            continue
        stands[name] = date
        if date > today:
            found.append(f"{name}: Stand date {date} is in the future")
        if newest and date < newest:
            found.append(f"{name}: Stand date {date} is older than the newest release "
                         f"({newest}) in CHANGELOG.md")
    if len(set(stands.values())) > 1:
        found.append("Stand dates differ: " + ", ".join(f"{n} {d}" for n, d in stands.items()))
    return found


def main() -> int:
    findings = check(ROOT, datetime.date.today())
    for line in findings:
        print(f"check_readme_fresh: {line}", file=sys.stderr)
    if findings:
        return 1
    print("READMEs are current.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
