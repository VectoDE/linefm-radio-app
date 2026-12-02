#!/usr/bin/env python3
"""Keeps the screenshot mode out of every release build.

Policy: the screenshot mode (fixed demo titles, logo-only artwork, separate
Android application id) exists only in local capture builds made with
--dart-define=SCREENSHOT_MODE=true. It is a compile-time constant that
defaults to false, so normal builds drop the demo data in tree shaking.

Usage:
  python3 -I tool/check_screenshot_mode.py --config
      Static check of the repository: no workflow, packaging file or config
      file sets SCREENSHOT_MODE=true, except .github/workflows/screenshots.yml,
      which must use no secrets, no signing material, no release or store build
      and upload only shots-* and screenshots-result artifacts.
  python3 -I tool/check_screenshot_mode.py PATH [PATH ...]
      Scans built packages (zip based: aab, apk, msix, ipa, zip, ...) and
      directories for the demo data and the screenshot application id and
      fails on a hit.

Standard library only.
"""

from __future__ import annotations

import re
import sys
import zipfile
from pathlib import Path

# Strings that exist in a binary only when the screenshot mode was built in.
MARKERS: tuple[bytes, ...] = (
    b"Demo-Interpret",
    b"Demotitel",
    b"Demo Artist",
    b"Demo Track",
    b"de.linefm.app.screenshots",
    b"LINEFM Screenshots",
)

CONFIG_FILES = (
    ".github/workflows/*.yml",
    "config/*.json",
    "config/*.yaml",
    "packaging/**/*",
)

ENABLES = re.compile(r"""SCREENSHOT_MODE["']?\s*[=:]\s*["']?true\b""", re.IGNORECASE)

# The one workflow that may build with the mode: it makes capture builds with their
# own application id and must stay apart from everything that signs, releases or
# uploads to a store. Owner decision 2026-12-02.
CAPTURE_WORKFLOW = ".github/workflows/screenshots.yml"
CAPTURE_FORBIDDEN = (
    (re.compile(r"\bsecrets\.", re.IGNORECASE), "uses secrets"),
    (
        re.compile(r"keystore|key\.properties|signing|codesign|notariz|provisioning|\.p12|\.pfx", re.IGNORECASE),
        "touches signing material",
    ),
    (
        re.compile(
            r"gh\s+release|upload-release|softprops|fastlane|\bsupply\b|\bdeliver\b|altool|notarytool|"
            r"flutter\s+build\s+(?:aab|appbundle|ipa|msix)|--release\b",
            re.IGNORECASE,
        ),
        "builds or uploads release or store output",
    ),
)
UPLOAD = re.compile(r"uses:\s*actions/upload-artifact@[^\n]*\n((?:[ \t]+(?=[^\s-])[^\n]*\n){1,8})")


def check_capture_workflow(text: str) -> list[str]:
    """Rules for the one workflow that may enable the mode."""
    errors = []
    for pattern, reason in CAPTURE_FORBIDDEN:
        match = pattern.search(text)
        if match:
            errors.append(f"{CAPTURE_WORKFLOW}: {reason} ({match.group(0)!r})")
    # Every artifact upload carries captures only (shots-*, or the gallery result).
    for block in UPLOAD.finditer(text):
        name = re.search(r"name:\s*(\S+)", block.group(1))
        label = name.group(1) if name else "?"
        if not re.match(r"(shots-|screenshots-result$)", label):
            errors.append(f"{CAPTURE_WORKFLOW}: artifact upload that is not a capture ({label})")
    return errors


def check_config(root: Path) -> list[str]:
    errors: list[str] = []
    seen: set[Path] = set()
    for pattern in CONFIG_FILES:
        for path in root.glob(pattern):
            if path.is_file() and path not in seen:
                seen.add(path)
                text = path.read_text(encoding="utf-8", errors="replace")
                rel = path.relative_to(root).as_posix()
                if rel == CAPTURE_WORKFLOW:
                    errors += check_capture_workflow(text)
                elif ENABLES.search(text):
                    errors.append(f"{rel}: enables SCREENSHOT_MODE")
    return errors


def _scan_bytes(label: str, data: bytes) -> list[str]:
    # Android stores resource strings and manifest values as UTF-16 in
    # binary XML, so look for both encodings.
    hits = []
    for m in MARKERS:
        if m in data or m.decode().encode("utf-16-le") in data:
            hits.append(f"{label}: contains screenshot mode marker {m.decode()!r}")
    return hits


def scan_zip(path: Path) -> list[str]:
    errors: list[str] = []
    with zipfile.ZipFile(path) as zf:
        for info in zf.infolist():
            if info.is_dir():
                continue
            errors += _scan_bytes(f"{path}!{info.filename}", zf.read(info))
    return errors


def scan_path(path: Path) -> list[str]:
    if path.is_dir():
        errors: list[str] = []
        for child in sorted(path.rglob("*")):
            if child.is_file():
                errors += scan_path(child)
        return errors
    if zipfile.is_zipfile(path):
        return scan_zip(path)
    return _scan_bytes(str(path), path.read_bytes())


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    errors: list[str] = []
    scanned = 0
    for arg in argv:
        if arg == "--config":
            errors += check_config(Path.cwd())
            continue
        path = Path(arg)
        if not path.exists():
            errors.append(f"{arg}: not found")
            continue
        scanned += 1
        errors += scan_path(path)
    for line in errors:
        print(f"::error::{line}")
    if not errors:
        print(f"OK: no screenshot mode in release builds ({scanned} package path(s) scanned)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
