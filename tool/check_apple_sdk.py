#!/usr/bin/env python3
"""Checks that a built Apple app meets the App Store upload minimums.

Apple accepts uploads only from Xcode 26 with the iOS 26 or macOS 26 SDK since
2026-04-28 (https://developer.apple.com/news/upcoming-requirements/, checked
2026-12-02). Xcode writes the SDK and Xcode build it used into the app's
Info.plist (DTSDKName, DTPlatformVersion, DTXcode). This script reads those
keys from the built .app and fails before the upload when they are too old, so
a runner image change cannot ship a build that App Store Connect rejects.

Usage:
  python3 -I tool/check_apple_sdk.py --min-major 26 PATH/TO/Runner.app

Standard library only.
"""

from __future__ import annotations

import argparse
import plistlib
import sys
from collections.abc import Mapping
from pathlib import Path


def info_plist(app: Path) -> Path:
    """Returns the Info.plist of an iOS (flat) or macOS (Contents/) bundle."""
    for candidate in (app / "Contents" / "Info.plist", app / "Info.plist"):
        if candidate.is_file():
            return candidate
    raise FileNotFoundError(f"{app}: no Info.plist found")


def major(version: str) -> int:
    """First number of a version string such as 26.1 or 26."""
    head = version.strip().split(".")[0]
    if not head.isdigit():
        raise ValueError(f"not a version: {version!r}")
    return int(head)


def check(info: Mapping[str, object], min_major: int) -> list[str]:
    """Returns problems; an empty list means the build may be uploaded."""
    problems: list[str] = []
    sdk = info.get("DTSDKName")
    platform_version = info.get("DTPlatformVersion")
    xcode = info.get("DTXcode")
    if not isinstance(sdk, str) or not isinstance(platform_version, str):
        problems.append("DTSDKName or DTPlatformVersion missing (not built by Xcode?)")
    else:
        try:
            if major(platform_version) < min_major:
                problems.append(
                    f"built with SDK {sdk} ({platform_version}), "
                    f"App Store needs SDK {min_major} or later"
                )
        except ValueError as err:
            problems.append(f"DTPlatformVersion: {err}")
    # DTXcode encodes the version as digits, for example "2610" for 26.1.
    if not isinstance(xcode, str) or not xcode.isdigit() or len(xcode) < 3:
        problems.append("DTXcode missing or not numeric")
    elif int(xcode[:-2]) < min_major:
        problems.append(f"built with Xcode {xcode}, App Store needs Xcode {min_major} or later")
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Checks the Xcode and SDK versions of built Apple apps.")
    parser.add_argument("--min-major", type=int, default=26)
    parser.add_argument("apps", nargs="+", type=Path)
    args = parser.parse_args(argv)
    failed = False
    for app in args.apps:
        try:
            path = info_plist(app)
            with path.open("rb") as handle:
                info = plistlib.load(handle)
        except (OSError, plistlib.InvalidFileException) as err:
            print(f"::error::{app}: {err}")
            failed = True
            continue
        problems = check(info, args.min_major)
        for problem in problems:
            print(f"::error::{app}: {problem}")
        if problems:
            failed = True
        else:
            print(f"{app}: SDK {info['DTSDKName']}, Xcode {info['DTXcode']} OK")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
