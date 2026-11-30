#!/usr/bin/env python3
"""Checks the title and body of a change proposal.

- The title follows Conventional Commits: type(scope)!: description, with
  type one of TYPES. The squash commit uses this title, so the release
  version calculation (tool/release/next_version.dart) can rely on it.
- feat and fix need a German release note: a section "## Versionshinweis"
  in the body with at least one line of text that is not a comment.

Usage: PR_TITLE=... PR_BODY=... python3 tool/ci/check_pr_meta.py
Exit 1 with a GitHub error annotation per finding.
"""
import os
import re
import sys

TYPES = ("feat", "fix", "perf", "refactor", "docs", "test", "build", "ci",
         "chore", "style", "revert", "security")
TITLE_RE = re.compile(
    r"^(?P<type>[a-z]+)(\([a-z0-9][a-z0-9._/-]*\))?(?P<bang>!)?: \S.*$")
NOTE_TYPES = ("feat", "fix")
NOTE_HEADING = "## Versionshinweis"


def release_note(body):
    """Text of the "## Versionshinweis" section without comments, or ''."""
    text = re.sub(r"<!--.*?-->", "", body or "", flags=re.S)
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if line.strip().lower() == NOTE_HEADING.lower():
            out = []
            for rest in lines[i + 1:]:
                if rest.startswith("## "):
                    break
                out.append(rest)
            return "\n".join(out).strip()
    return ""


def findings(title, body):
    m = TITLE_RE.match(title or "")
    if not m or m.group("type") not in TYPES:
        return [f"Title must follow Conventional Commits "
                f"('type(scope): description', type one of {', '.join(TYPES)}): {title!r}"]
    if m.group("type") in NOTE_TYPES and not release_note(body):
        return [f"{m.group('type')} needs a German release note: add a "
                f"'{NOTE_HEADING}' section with at least one sentence."]
    return []


def main():
    result = findings(os.environ.get("PR_TITLE", ""), os.environ.get("PR_BODY", ""))
    for f in result:
        print(f"::error::{f}")
    return 1 if result else 0


if __name__ == "__main__":
    sys.exit(main())
