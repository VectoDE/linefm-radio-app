#!/usr/bin/env python3
"""Keeps the self-updater out of every store build.

Policy: the updater exists only in the direct downloads (Windows setup, macOS
DMG). It is controlled by the build value UPDATER_ENABLED, which defaults to
false. Store builds (Google Play, App Store, Mac App Store, Microsoft Store,
Snap, Flathub) must never enable it and must not contain updater code.

Usage:
  python3 -I tool/check_store_updater.py --config
      Static check of the repository: store workflows and packaging files do not
      set UPDATER_ENABLED=true, the example config keeps it off, and every
      "flutter build" in a store workflow passes UPDATER_ENABLED=false
      explicitly.
  python3 -I tool/check_store_updater.py PATH [PATH ...]
      Scans built store packages (zip based: aab, apk, msix, ipa, zip) and
      directories (for example a built .app) for updater markers and fails on
      a hit.

Standard library only.
"""

from __future__ import annotations

import re
import sys
import zipfile
from pathlib import Path

# Strings that exist in a binary only when updater code or its keys were built in.
MARKERS: tuple[bytes, ...] = (
    b"UPDATER_ENABLED",
    b"UPDATER_ED25519",
    b"core/update/update_service",
    b"features/update/update_section",
    b"SUFeedURL",
    b"SUPublicEDKey",
    b"Sparkle.framework",
)

STORE_FILES = (
    ".github/workflows/store-*.yml",
    ".github/workflows/flathub-prep.yml",
    "packaging/snap/**/*",
    "packaging/flathub/**/*",
    "packaging/ios/**/*",
    "packaging/macos/**/*",
    "packaging/windows/**/*",
    "packaging/android/**/*",
)
# Files whose "flutter build" commands must carry the explicit off switch,
# with the build targets the rule covers (None = every target). build.yml also
# builds the direct downloads (Windows setup, macOS DMG, Linux setup AppImage),
# so only the targets that never ship an updater are listed there.
BUILD_SWITCH_RULES: dict[str, tuple[str, ...] | None] = {
    ".github/workflows/store-apple.yml": None,
    ".github/workflows/store-microsoft.yml": None,
    ".github/workflows/flatpak-check.yml": None,
    "packaging/snap/snapcraft.yaml": None,
    ".github/workflows/build.yml": ("apk", "appbundle", "aar", "web", "ios"),
}
BUILDING_STORE_WORKFLOWS = tuple(BUILD_SWITCH_RULES)

ENABLES = re.compile(r"""UPDATER_ENABLED["']?\s*[=:]\s*["']?true\b""", re.IGNORECASE)
BUILD_COMMAND = re.compile(r"flutter build (\w+)")
OFF_SWITCH = "--dart-define=UPDATER_ENABLED=false"


def check_config(root: Path) -> list[str]:
    errors: list[str] = []
    seen: set[Path] = set()
    for pattern in STORE_FILES:
        for path in root.glob(pattern):
            if path.is_file() and path not in seen:
                seen.add(path)
                text = path.read_text(encoding="utf-8", errors="replace")
                if ENABLES.search(text):
                    errors.append(f"{path.relative_to(root)}: store build enables UPDATER_ENABLED")
    example = root / "config/updater.example.yaml"
    if example.is_file():
        for line in example.read_text(encoding="utf-8").splitlines():
            if re.match(r"\s*enabled\s*:\s*true\b", line):
                errors.append("config/updater.example.yaml: enabled must be false by default")
    for rel, targets in BUILD_SWITCH_RULES.items():
        wf = root / rel
        if not wf.is_file():
            errors.append(f"{rel}: missing")
            continue
        # Join shell line continuations so a multi-line command is one command.
        joined = wf.read_text(encoding="utf-8").replace("\\\n", " ")
        for line in joined.splitlines():
            match = BUILD_COMMAND.search(line)
            if not match or line.lstrip().startswith("#") or OFF_SWITCH in line:
                continue
            if targets is None or match.group(1) in targets:
                errors.append(f"{rel}: 'flutter build' without {OFF_SWITCH}: {line.strip()[:100]}")
    return errors


def _scan_bytes(label: str, data: bytes) -> list[str]:
    return [f"{label}: contains updater marker {m.decode()!r}" for m in MARKERS if m in data]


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
        print(f"OK: no updater in store builds ({scanned} package path(s) scanned)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
