"""Rates the Android scan reports (MobSF scorecard, apkleaks) by severity.

Findings of severity medium or higher fail the gate unless the allowlist
names them with a reason and an expiry date that has not passed. Writes a
Markdown summary to stdout; exit code 1 when blocking findings remain.

Usage:
  python3 -I tool/ci/mobile_scan_gate.py --mobsf scorecard.json \
      --apkleaks apkleaks.json --allowlist .mobsf/allowlist.tsv

Allowlist format (tab separated, lines starting with # are comments):
  <tool>  <finding id>  <expires YYYY-MM-DD>  <reason>
<tool> is "mobsf" (finding id = scorecard title) or "apkleaks" (finding id =
"<pattern name>:<match>").
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sys
from dataclasses import dataclass
from pathlib import Path

# MobSF scorecard sections: "high" and "warning" (medium) block.
MOBSF_BLOCKING = ("high", "warning")

# apkleaks patterns that only list public strings (links, addresses);
# every other pattern is a possible secret and counts as medium.
APKLEAKS_INFO = frozenset({"LinkFinder", "IP_Address", "Mac_Address", "Mailto"})

# apkleaks' JSON_Web_Token pattern also matches plain version strings such as
# "version=18.2.0". A real JWT is three base64url parts with a JSON header
# ("eyJ" = base64 of '{"'), so only matches of that shape count.
JWT_SHAPE = re.compile(r"eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*")


@dataclass(frozen=True)
class Finding:
    tool: str
    ident: str
    severity: str


def mobsf_findings(data: object) -> list[Finding]:
    out: list[Finding] = []
    if not isinstance(data, dict):
        raise ValueError("MobSF scorecard is not a JSON object")
    for section in MOBSF_BLOCKING:
        items = data.get(section) or []
        if not isinstance(items, list):
            raise ValueError(f"MobSF section {section} is not a list")
        for item in items:
            title = item.get("title") if isinstance(item, dict) else None
            if isinstance(title, str) and title:
                out.append(Finding("mobsf", title, "high" if section == "high" else "medium"))
    return out


def apkleaks_findings(data: object) -> list[Finding]:
    out: list[Finding] = []
    if not isinstance(data, dict):
        raise ValueError("apkleaks report is not a JSON object")
    results = data.get("results") or []
    if not isinstance(results, list):
        raise ValueError("apkleaks results is not a list")
    for result in results:
        if not isinstance(result, dict):
            continue
        name = result.get("name")
        matches = result.get("matches") or []
        if not isinstance(name, str) or name in APKLEAKS_INFO or not isinstance(matches, list):
            continue
        for match in matches:
            if name == "JSON_Web_Token" and not (isinstance(match, str) and JWT_SHAPE.search(match)):
                continue
            out.append(Finding("apkleaks", f"{name}:{match}", "medium"))
    return out


def read_allowlist(path: Path, today: dt.date) -> set[tuple[str, str]]:
    """Active entries only: reason present and expiry not passed."""
    allowed: set[tuple[str, str]] = set()
    if not path.exists():
        return allowed
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 4 or not parts[3].strip():
            raise ValueError(f"allowlist entry without reason: {line!r}")
        expires = dt.date.fromisoformat(parts[2].strip())
        if expires >= today:
            allowed.add((parts[0].strip(), parts[1].strip()))
    return allowed


def gate(findings: list[Finding], allowed: set[tuple[str, str]]) -> list[Finding]:
    return [f for f in findings if (f.tool, f.ident) not in allowed]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Rates the Android scan reports by severity.")
    parser.add_argument("--mobsf", type=Path, required=True)
    parser.add_argument("--apkleaks", type=Path, required=True)
    parser.add_argument("--allowlist", type=Path, required=True)
    parser.add_argument("--today", type=dt.date.fromisoformat, default=None)
    args = parser.parse_args(argv)
    today = args.today or dt.datetime.now(dt.timezone.utc).date()

    findings = mobsf_findings(json.loads(args.mobsf.read_text(encoding="utf-8")))
    # apkleaks writes no file when it found nothing.
    if args.apkleaks.exists() and args.apkleaks.stat().st_size > 0:
        findings += apkleaks_findings(json.loads(args.apkleaks.read_text(encoding="utf-8")))
    blocked = gate(findings, read_allowlist(args.allowlist, today))

    lines = [f"**Android scan gate:** {len(findings)} finding(s) of medium or higher, {len(blocked)} blocking"]
    for f in findings:
        mark = "blocking" if f in blocked else "allowlisted"
        lines.append(f"- {f.tool} ({f.severity}, {mark}): {f.ident}")
    text = "\n".join(lines) + "\n"
    sys.stdout.write(text)
    # The script writes the job summary itself, so the step needs no pipe
    # that could hide its exit code.
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write(text)
    if blocked:
        sys.stdout.write("::error::Android scan found blocking findings of medium or higher\n")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
