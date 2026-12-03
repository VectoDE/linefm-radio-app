#!/usr/bin/env python3
"""Render every Mermaid diagram of the README files and docs/ once, so a syntax error fails the check.

GitHub shows a broken diagram as a red error box; nobody sees it before the page is open.
This script finds all Markdown files with a ```mermaid fence and hands each to the Mermaid
command line (tool/mermaid, version and hashes pinned in package-lock.json). The command
line renders all diagrams of a file in one browser session and exits non-zero when one of
them does not parse. Rendering is the same Mermaid library that GitHub uses.

Usage:
  npm ci --ignore-scripts --prefix tool/mermaid
  python3 tool/check_mermaid.py [--list]

Environment:
  PUPPETEER_EXECUTABLE_PATH  Chrome or Chromium to use (the runner image has one)

  --list  only print the files and the number of diagrams (no browser needed)
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FENCE = re.compile(r"^```mermaid[ \t]*$", re.M)


def diagram_files(root: Path) -> dict[Path, int]:
    """Markdown files with at least one Mermaid fence, with the number of diagrams."""
    candidates = sorted(root.glob("*.md")) + sorted((root / "docs").rglob("*.md"))
    found: dict[Path, int] = {}
    for path in candidates:
        count = len(FENCE.findall(path.read_text(encoding="utf-8")))
        if count:
            found[path] = count
    return found


def mmdc_command(root: Path) -> list[str]:
    name = "mmdc.cmd" if os.name == "nt" else "mmdc"
    binary = root / "tool" / "mermaid" / "node_modules" / ".bin" / name
    return [str(binary)]


def check_file(root: Path, path: Path, work: Path, puppeteer_config: Path) -> str | None:
    """Return the error output when the file's diagrams do not render, else None."""
    out = work / (path.relative_to(root).as_posix().replace("/", "__") + ".out.md")
    result = subprocess.run(
        mmdc_command(root)
        + [
            "--quiet",
            "--puppeteerConfigFile", str(puppeteer_config),
            "--input", str(path),
            "--output", str(out),
            "--outputFormat", "svg",
        ],
        capture_output=True,
        text=True,
        check=False,
        timeout=600,
    )
    if result.returncode == 0:
        return None
    return (result.stderr or result.stdout).strip() or f"exit code {result.returncode}"


def main(argv: list[str]) -> int:
    files = diagram_files(ROOT)
    total = sum(files.values())
    if "--list" in argv:
        for path, count in files.items():
            print(f"{path.relative_to(ROOT).as_posix()}: {count}")
        print(f"{total} diagram(s) in {len(files)} file(s).")
        return 0
    if not mmdc_command(ROOT)[0] or not Path(mmdc_command(ROOT)[0]).is_file():
        print("Mermaid command line is not installed: "
              "npm ci --ignore-scripts --prefix tool/mermaid", file=sys.stderr)
        return 2
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        config = work / "puppeteer.json"
        # The runner has no user namespace for the Chrome sandbox; the page is our own
        # Markdown, not a third-party site.
        config.write_text(json.dumps({"args": ["--no-sandbox", "--disable-setuid-sandbox"]}))
        for path in files:
            rel = path.relative_to(ROOT).as_posix()
            error = check_file(ROOT, path, work, config)
            if error is None:
                print(f"ok    {rel} ({files[path]} diagram(s))")
            else:
                failures += 1
                print(f"FAIL  {rel}\n{error}")
    if failures:
        print(f"{failures} file(s) with a Mermaid syntax error.", file=sys.stderr)
        return 1
    print(f"All {total} Mermaid diagrams in {len(files)} files render.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
