#!/usr/bin/env python3
"""German user section of the release notes from merged change proposals.

Input: JSON from `gh pr list --state merged --json number,title,body,mergeCommit`.
The proposals are selected by commit, not by time: only those whose merge
commit lies in the release range (`git log --format=%H <last>..HEAD`, passed
as --shas) count. A time filter is not enough, because GitHub stamps the merge
time of a proposal about a second after the merge commit's own date, so the
proposal merged right before the previous release would show up again.
Each feat, fix, perf or security proposal contributes its "## Versionshinweis"
text (tool/ci/check_pr_meta.py); without one, the description from the
title is used. Other types are left out: they do not change the app.

Usage: python3 tool/release/release_notes_de.py prs.json [--shas shas.txt]
(Markdown on stdout; without --shas every proposal in the file counts)
"""
import importlib.util
import json
import sys
from pathlib import Path

_spec = importlib.util.spec_from_file_location(
    "check_pr_meta", Path(__file__).resolve().parents[1] / "ci" / "check_pr_meta.py")
assert _spec is not None and _spec.loader is not None
_meta = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_meta)
TITLE_RE = _meta.TITLE_RE
release_note = _meta.release_note

SECTIONS = (("feat", "Neu"), ("perf", "Verbessert"), ("fix", "Behoben"),
            ("security", "Sicherheit"))


def entry(pr):
    m = TITLE_RE.match(pr.get("title") or "")
    if not m:
        return None, None
    note = release_note(pr.get("body"))
    text = " ".join(note.split()) if note else pr["title"].split(": ", 1)[1]
    return m.group("type"), text


def in_range(prs, shas):
    """Keep the proposals whose merge commit is in `shas` (None: keep all)."""
    if shas is None:
        return list(prs)
    return [p for p in prs if (p.get("mergeCommit") or {}).get("oid") in shas]


def render(prs, shas=None):
    prs = in_range(prs, shas)
    groups = {kind: [] for kind, _ in SECTIONS}
    for pr in sorted(prs, key=lambda p: p.get("number", 0)):
        kind, text = entry(pr)
        if kind in groups:
            groups[kind].append(text)
    out = []
    for kind, heading in SECTIONS:
        if groups[kind]:
            out.append(f"#### {heading}\n")
            out.extend(f"- {t}" for t in groups[kind])
            out.append("")
    if not out:
        return "Keine für Nutzer sichtbaren Änderungen.\n"
    return "\n".join(out)


def main(argv):
    shas = None
    if len(argv) > 3 and argv[2] == "--shas":
        with open(argv[3], encoding="utf-8") as fh:
            shas = {line.strip() for line in fh if line.strip()}
    with open(argv[1], encoding="utf-8") as fh:
        sys.stdout.write(render(json.load(fh), shas))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
