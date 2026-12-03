#!/usr/bin/env python3
"""Compare the live GitHub settings of the repository with the committed target state.

The target state is .github/repo-settings.json. Everything that cannot be reviewed in a
change proposal (description, topics, homepage, merge options, features, rulesets, milestones,
discussion categories, pinned tickets) is read from the GitHub API and compared with it, so
drift between the settings and the documentation shows up in a weekly run instead of by
accident.

Keys of the target file (a key that is missing is not checked):
  description, homepage        exact text
  topics                       the live topics must contain all of these
  flags                        repository fields that must have the given value
                               (has_discussions, has_wiki, allow_squash_merge, ...)
  rulesets                     names that must exist
  milestones                   titles that must exist
  discussion_categories        names that must exist
  min_pinned_issues            at least this many pinned tickets

Usage:
  python3 tool/check_repo_settings.py --repo OWNER/NAME     live check, needs the gh CLI and a token
  python3 tool/check_repo_settings.py --validate            only check the target file itself (offline)
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any, Callable, cast

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / ".github" / "repo-settings.json"
KNOWN_KEYS = {
    "description", "homepage", "topics", "flags", "rulesets", "milestones",
    "discussion_categories", "min_pinned_issues",
}

GRAPHQL = """
query($owner: String!, $name: String!) {
  repository(owner: $owner, name: $name) {
    milestones(first: 50) { nodes { title } }
    discussionCategories(first: 50) { nodes { name } }
    pinnedIssues(first: 10) { totalCount }
  }
}
"""


def validate_target(target: Any) -> list[str]:
    if not isinstance(target, dict):
        return ["target file: must be a JSON object"]
    target = cast("dict[str, Any]", target)
    found = [f"target file: unknown key {key!r}" for key in sorted(set(target) - KNOWN_KEYS)]
    for key in ("topics", "rulesets", "milestones", "discussion_categories"):
        value = target.get(key, [])
        if not isinstance(value, list) or not all(isinstance(v, str) for v in cast("list[Any]", value)):
            found.append(f"target file: {key} must be a list of strings")
    if not isinstance(target.get("flags", {}), dict):
        found.append("target file: flags must be an object")
    return found


def compare(target: dict[str, Any], live: dict[str, Any]) -> list[str]:
    """Differences between the target and the live state (both plain dictionaries)."""
    found: list[str] = []
    for key in ("description", "homepage"):
        if key in target and live.get(key) != target[key]:
            found.append(f"{key}: live {live.get(key)!r}, target {target[key]!r}")
    missing = sorted(set(target.get("topics", [])) - set(live.get("topics", [])))
    if missing:
        found.append("topics missing: " + ", ".join(missing))
    flags = live.get("flags", {})
    for key, want in target.get("flags", {}).items():
        # The repository API only returns some flags (merge methods, auto-merge,
        # branch deletion) to admins; a workflow token cannot see them.
        if key not in flags:
            continue
        if flags.get(key) != want:
            found.append(f"{key}: live {live.get('flags', {}).get(key)!r}, target {want!r}")
    for key, label in (
        ("rulesets", "rulesets"),
        ("milestones", "milestones"),
        ("discussion_categories", "discussion categories"),
    ):
        missing = sorted(set(target.get(key, [])) - set(live.get(key, [])))
        if missing:
            found.append(f"{label} missing: " + ", ".join(missing))
    if "min_pinned_issues" in target and live.get("pinned_issues", 0) < target["min_pinned_issues"]:
        found.append(
            f"pinned tickets: live {live.get('pinned_issues', 0)}, "
            f"target at least {target['min_pinned_issues']}"
        )
    return found


def live_hidden(target: dict[str, Any], live: dict[str, Any]) -> list[str]:
    """Target flags that the live state does not contain (token without admin rights)."""
    flags = live.get("flags", {})
    return sorted(k for k in target.get("flags", {}) if k not in flags)


def gh_json(args: list[str]) -> Any:
    result = subprocess.run(
        ["gh", *args], capture_output=True, text=True, encoding="utf-8", check=True, timeout=120
    )
    return json.loads(result.stdout)


def fetch_live(repo: str, run: Callable[[list[str]], Any] = gh_json) -> dict[str, Any]:
    owner, name = repo.split("/", 1)
    info = run(["api", f"repos/{repo}"])
    rulesets = run(["api", f"repos/{repo}/rulesets"])
    graph = run([
        "api", "graphql", "-f", f"query={GRAPHQL}", "-F", f"owner={owner}", "-F", f"name={name}",
    ])["data"]["repository"]
    flag_keys = [
        k for k, v in info.items() if isinstance(v, bool)
    ]
    return {
        "description": info.get("description"),
        "homepage": info.get("homepage"),
        "topics": info.get("topics", []),
        "flags": {k: info[k] for k in flag_keys},
        "rulesets": [r["name"] for r in rulesets],
        "milestones": [n["title"] for n in graph["milestones"]["nodes"]],
        "discussion_categories": [n["name"] for n in graph["discussionCategories"]["nodes"]],
        "pinned_issues": graph["pinnedIssues"]["totalCount"],
    }


def summary(doc: str | None) -> str:
    """First paragraph of a docstring; empty when the module has none."""
    return (doc or "").split("\n\n", 1)[0]


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=summary(__doc__))
    parser.add_argument("--repo", help="OWNER/NAME for the live check")
    parser.add_argument("--validate", action="store_true", help="check the target file only")
    parser.add_argument("--target", type=Path, default=TARGET)
    args = parser.parse_args(argv)

    try:
        target = json.loads(args.target.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as e:
        print(f"{args.target}: {e}", file=sys.stderr)
        return 1
    findings = validate_target(target)
    live_state: dict[str, Any] = {}
    if not findings and not args.validate:
        if not args.repo:
            parser.error("--repo is required unless --validate is given")
        live_state = fetch_live(args.repo)
        findings = compare(target, live_state)
    if not args.validate and args.repo and not findings:
        hidden = live_hidden(target, live_state)
        if hidden:
            print("Not readable with this token, not compared: " + ", ".join(hidden))
    for line in findings:
        print(line)
    if findings:
        print(f"{len(findings)} difference(s) from the target state.", file=sys.stderr)
        return 1
    print("Repository settings match the target state." if not args.validate
          else "Target file is valid.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
