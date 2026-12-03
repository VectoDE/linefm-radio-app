#!/usr/bin/env python3
"""Map the installer UI screenshots to the capture tree.

    python3 tool/screenshots/map_installer.py installer/ui/build/screenshots OUT

installer/ui/test/screenshots_test.dart writes `<page>-<lang>-<mode>.png` for Windows
and `<os>-<page>-<lang>-<mode>.png` for macOS and Linux. This script copies them to
OUT/installer-<os>/<surface>__<state>__<theme>__<lang>.png (see inventory.json).
"""

from __future__ import annotations

import re
import shutil
import sys
from pathlib import Path

# page -> (surface, state)
PAGES = {
    "01-willkommen": ("welcome", "default"),
    "02-lizenz": ("license", "default"),
    "03-optionen": ("options", "default"),
    "04-fortschritt": ("progress", "default"),
    "05-app-laeuft": ("app-running", "default"),
    "06-fertig": ("finish", "default"),
    "07-fehler": ("finish", "error"),
    "08-update": ("update", "default"),
    "09-deinstallieren": ("uninstall", "default"),
}
NAME = re.compile(r"^(?:(?P<os>macos|linux)-)?(?P<page>\d\d-[a-z-]+)-(?P<lang>de|en)-(?P<mode>dark|light)\.png$")


def map_name(file_name: str) -> str | None:
    """Relative target path for one screenshot file name, or None if it does not fit."""
    match = NAME.match(file_name)
    if not match or match["page"] not in PAGES:
        return None
    surface, state = PAGES[match["page"]]
    platform = f"installer-{match['os'] or 'windows'}"
    return f"{platform}/{surface}__{state}__{match['mode']}__{match['lang']}.png"


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    source, out = Path(argv[0]), Path(argv[1])
    copied = 0
    for path in sorted(source.glob("*.png")):
        target = map_name(path.name)
        if target is None:
            continue
        (out / target).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, out / target)
        copied += 1
    print(f"{copied} installer screenshots mapped into {out}")
    return 0 if copied else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
