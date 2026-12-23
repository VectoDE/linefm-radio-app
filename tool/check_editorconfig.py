#!/usr/bin/env python3
"""Check the tracked files against .editorconfig.

Reads the index content (git show :<path>), not the working tree, so a
core.autocrlf checkout does not produce false findings. Checks the rules that
matter for a clean history: final newline, trailing whitespace, line endings
and charset. Indentation is not checked (Makefiles and generated files are
tab-indented on purpose).

Usage:
  python3 tool/check_editorconfig.py [--root DIR] [--editorconfig PATH]

Prints one ::error line per finding and exits 1 when there is one.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

BRACES = re.compile(r"\{([^{}]*)\}")


def expand(pattern: str) -> list[str]:
    """Expand the editorconfig brace alternatives ({kt,kts} -> kt, kts)."""
    match = BRACES.search(pattern)
    if not match:
        return [pattern]
    head, tail = pattern[: match.start()], pattern[match.end():]
    out = []
    for alternative in match.group(1).split(","):
        out.extend(expand(f"{head}{alternative}{tail}"))
    return out


def glob_regex(pattern: str) -> str:
    """An editorconfig glob as a regex: '*' stops at '/', '**' crosses it."""
    out = []
    index = 0
    while index < len(pattern):
        char = pattern[index]
        if char == "*":
            if pattern[index:index + 2] == "**":
                out.append(".*")
                index += 2
                continue
            out.append("[^/]*")
        elif char == "?":
            out.append("[^/]")
        else:
            out.append(re.escape(char))
        index += 1
    return "".join(out)


def matches(pattern: str, rel: str) -> bool:
    """Does an editorconfig pattern apply to the repository-relative path?"""
    for variant in expand(pattern):
        regex = glob_regex(variant)
        name = rel if "/" in variant else rel.rsplit("/", 1)[-1]
        if re.fullmatch(regex, name):
            return True
    return False


def load(path: Path) -> list[tuple[str, dict[str, str]]]:
    """The sections of an .editorconfig in file order."""
    sections: list[tuple[str, dict[str, str]]] = []
    current: dict[str, str] | None = None
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line[0] in "#;":
            continue
        if line.startswith("[") and line.endswith("]"):
            current = {}
            sections.append((line[1:-1], current))
        elif "=" in line and current is not None:
            key, _, value = line.partition("=")
            current[key.strip().lower()] = value.strip().lower()
    return sections


def effective(sections: list[tuple[str, dict[str, str]]], rel: str) -> dict[str, str]:
    """The rules for one path: later matching sections win."""
    rules: dict[str, str] = {}
    for pattern, values in sections:
        if matches(pattern, rel):
            rules.update(values)
    return rules


def findings(rel: str, content: bytes, sections: list[tuple[str, dict[str, str]]]) -> list[str]:
    """Violated rules for one file (empty when it is fine)."""
    if b"\x00" in content[:8000]:
        return []  # binary files (images, icons, archives) have no line rules
    rules = effective(sections, rel)
    try:
        text = content.decode("utf-8")
    except UnicodeDecodeError:
        return ["charset: not UTF-8"] if rules.get("charset") == "utf-8" else []
    out = []
    if rules.get("end_of_line", "lf") == "lf" and "\r" in text:
        out.append("end_of_line: expected LF")
    if rules.get("insert_final_newline") == "true" and text and not text.endswith("\n"):
        out.append("insert_final_newline: missing final newline")
    if rules.get("trim_trailing_whitespace") == "true":
        for number, line in enumerate(text.splitlines(), 1):
            if line != line.rstrip():
                out.append(f"trim_trailing_whitespace: line {number}")
                break
    return out


def tracked(root: Path) -> list[str]:
    out = subprocess.run(["git", "-C", str(root), "ls-files"], capture_output=True, text=True,
                         encoding="utf-8", check=True).stdout
    return [line for line in out.splitlines() if line]


def index_content(root: Path, rel: str) -> bytes:
    return subprocess.run(["git", "-C", str(root), "show", f":{rel}"], capture_output=True,
                          check=True).stdout


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Check the tracked files against .editorconfig.")
    ap.add_argument("--root", type=Path, default=Path.cwd())
    ap.add_argument("--editorconfig", type=Path, help="default: <root>/.editorconfig")
    args = ap.parse_args(argv)
    config = args.editorconfig or args.root / ".editorconfig"
    if not config.is_file():
        print(f"::error::no .editorconfig at {config}")
        return 1
    sections = load(config)
    files = tracked(args.root)
    count = 0
    for rel in files:
        for finding in findings(rel, index_content(args.root, rel), sections):
            print(f"::error file={rel}::{finding}")
            count += 1
    print(f"checked {len(files)} files: {count} finding(s)")
    return 1 if count else 0


if __name__ == "__main__":
    sys.exit(main())
