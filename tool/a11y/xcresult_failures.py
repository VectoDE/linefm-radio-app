#!/usr/bin/env python3
"""Prints the failure messages of an xcresult test tree as Markdown.

Input: the JSON of `xcrun xcresulttool get test-results tests --path X`.
Every node of type "Failure Message" is listed under its test case; for
the iOS accessibility audit that is one line per audit finding (element,
audit type, description).

Usage: python3 tool/a11y/xcresult_failures.py tests.json
"""
from __future__ import annotations

import json
import sys
from pathlib import Path


def failures(node: dict, test: str = "") -> list[tuple[str, str]]:
    """(test case, message) of every failure message below [node]."""
    kind = node.get("nodeType", "")
    name = str(node.get("name", ""))
    if kind == "Test Case":
        test = name
    found = [(test, name)] if kind == "Failure Message" else []
    for child in node.get("children") or []:
        if isinstance(child, dict):
            found += failures(child, test)
    return found


def markdown(data: dict) -> str:
    rows: list[tuple[str, str]] = []
    for node in data.get("testNodes") or []:
        if isinstance(node, dict):
            rows += failures(node)
    if not rows:
        return "**iOS accessibility audit:** no failure messages in the result bundle\n"
    lines = [f"**iOS accessibility audit:** {len(rows)} failure message(s)", ""]
    lines += [f"- `{test}`: {msg}" for test, msg in rows]
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    print(markdown(json.loads(Path(argv[1]).read_text(encoding="utf-8"))), end="")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
