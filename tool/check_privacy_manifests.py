#!/usr/bin/env python3
"""Check the Apple privacy manifests of the native app targets.

For every target in TARGETS the script verifies that

  1. <dir>/PrivacyInfo.xcprivacy exists and is a well-formed property list,
  2. the Xcode project lists the manifest in the "Copy Bundle Resources" phase
     of that target (a file next to the sources is not enough, Xcode only
     bundles what the phase names),
  3. every required-reason API that the target's own Swift/Objective-C sources
     use is declared with a category, and every declared reason code is one
     Apple documents for that category.

Plugins bring their own manifests; Xcode merges them when archiving. That
part cannot be checked from the repository and is covered by the privacy
report of the archive on macOS.

Sources (Apple):
  https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api
  https://developer.apple.com/documentation/bundleresources/privacy-manifest-files

Usage: python3 tool/check_privacy_manifests.py   (exit 1 on any finding)
"""
from __future__ import annotations

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "PrivacyInfo.xcprivacy"

# (project directory, Xcode target name, source directory of the target)
TARGETS = (
    ("ios", "Runner", "ios/Runner"),
    ("ios", "LinefmWidgetExtension", "ios/LinefmWidget"),
    ("macos", "Runner", "macos/Runner"),
)

CATEGORY_PREFIX = "NSPrivacyAccessedAPICategory"

# Reason codes per category, as listed in the Apple documentation above.
REASONS = {
    "FileTimestamp": {"DDA9.1", "C617.1", "3B52.1", "0A2A.1"},
    "SystemBootTime": {"35F9.1", "8FFB.1", "3D61.1"},
    "DiskSpace": {"E174.1", "85F4.1", "7D9E.1", "B728.1"},
    "ActiveKeyboards": {"3EC4.1", "54BD.1"},
    "UserDefaults": {"CA92.1", "1C8F.1", "C56D.1", "AC6B.1"},
}

# Symbols from the same documentation that put an API in a category.
SYMBOLS = {
    "FileTimestamp": (
        r"creationDate|modificationDate|fileModificationDate|fileCreationDate|"
        r"NSFileCreationDate|NSFileModificationDate|contentModificationDateKey|"
        r"creationDateKey|contentAccessDateKey|getattrlist|fgetattrlist|"
        r"getattrlistbulk|\bf?stat\(|\blstat\(|\bfstatat\("
    ),
    "SystemBootTime": r"systemUptime|mach_absolute_time",
    "DiskSpace": (
        r"volumeAvailableCapacity\w*Key|volumeTotalCapacityKey|systemFreeSize|"
        r"systemSize|\bf?statfs\(|\bf?statvfs\("
    ),
    "ActiveKeyboards": r"activeInputModes",
    "UserDefaults": r"\bUserDefaults\b|\bNSUserDefaults\b",
}
SOURCE_SUFFIXES = {".swift", ".m", ".mm", ".h"}


def load_manifest(path: Path) -> tuple[dict | None, str | None]:
    """Parse a manifest. Returns (data, error)."""
    try:
        with path.open("rb") as handle:
            data = plistlib.load(handle)
    except FileNotFoundError:
        return None, f"{path}: manifest is missing"
    except Exception as error:  # plistlib raises several types
        return None, f"{path}: not a valid property list ({error})"
    if not isinstance(data, dict):
        return None, f"{path}: top level is not a dictionary"
    return data, None


def declared_categories(data: dict) -> dict[str, set[str]]:
    """Map short category name to the declared reason codes."""
    result: dict[str, set[str]] = {}
    for entry in data.get("NSPrivacyAccessedAPITypes", []) or []:
        name = str(entry.get("NSPrivacyAccessedAPIType", ""))
        short = name.removeprefix(CATEGORY_PREFIX)
        result.setdefault(short, set()).update(
            str(code) for code in entry.get("NSPrivacyAccessedAPITypeReasons", []) or []
        )
    return result


def check_declarations(label: str, data: dict) -> list[str]:
    """Reason codes must be documented and every declared category needs one."""
    problems = []
    for category, codes in declared_categories(data).items():
        if category not in REASONS:
            problems.append(f"{label}: unknown API category {CATEGORY_PREFIX}{category}")
            continue
        if not codes:
            problems.append(f"{label}: category {category} declares no reason")
        for code in sorted(codes - REASONS[category]):
            problems.append(f"{label}: reason {code} is not documented for {category}")
    return problems


def used_categories(source_dir: Path) -> dict[str, str]:
    """Categories whose symbols appear in the sources: category -> first file."""
    found: dict[str, str] = {}
    for path in sorted(source_dir.rglob("*")):
        if path.suffix not in SOURCE_SUFFIXES or not path.is_file():
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for category, pattern in SYMBOLS.items():
            if category not in found and re.search(pattern, text):
                found[category] = path.relative_to(source_dir).as_posix()
    return found


def check_usage(label: str, data: dict, source_dir: Path) -> list[str]:
    declared = declared_categories(data)
    return [
        f"{label}: {file} uses {category} APIs but the manifest does not declare {category}"
        for category, file in used_categories(source_dir).items()
        if category not in declared
    ]


def _block(text: str, start: int) -> str:
    """Text of the brace block that opens at or after `start`."""
    open_at = text.index("{", start)
    depth = 0
    for index in range(open_at, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[open_at : index + 1]
    raise ValueError("unbalanced braces in project file")


def target_bundles_manifest(pbxproj: str, target: str) -> tuple[bool, str]:
    """True if the Resources phase of the target contains the manifest."""
    match = re.search(r"isa = PBXNativeTarget;.*?name = %s;" % re.escape(target), pbxproj, re.S)
    if not match:
        return False, f"target {target} not found in project"
    # Walk back to the start of this target block to read its buildPhases.
    start = pbxproj.rfind("isa = PBXNativeTarget;", 0, match.end())
    block = pbxproj[start : match.end()]
    phases = re.search(r"buildPhases = \((.*?)\);", block, re.S)
    resources = re.search(r"(\w{24}) /\* Resources \*/", phases.group(1)) if phases else None
    if not resources:
        return False, f"target {target} has no Resources build phase"
    phase = re.search(r"%s /\* Resources \*/ = \{" % resources.group(1), pbxproj)
    if not phase:
        return False, f"Resources phase of {target} is not defined"
    body = _block(pbxproj, phase.start())
    if re.search(r"/\* %s in Resources \*/" % re.escape(MANIFEST), body):
        return True, ""
    return False, f"{MANIFEST} is not in Copy Bundle Resources of {target}"


def check_repository(root: Path) -> list[str]:
    problems: list[str] = []
    projects: dict[str, str] = {}
    for project, target, source in TARGETS:
        label = f"{source}/{MANIFEST}"
        data, error = load_manifest(root / source / MANIFEST)
        if error is not None:
            problems.append(error)
        elif data is not None:
            problems += check_declarations(label, data)
            problems += check_usage(label, data, root / source)
        if project not in projects:
            pbx = root / project / "Runner.xcodeproj" / "project.pbxproj"
            projects[project] = pbx.read_text(encoding="utf-8") if pbx.is_file() else ""
            if not projects[project]:
                problems.append(f"{pbx}: project file is missing")
        if projects[project]:
            ok, message = target_bundles_manifest(projects[project], target)
            if not ok:
                problems.append(f"{project}: {message}")
    return problems


def main(root: Path = ROOT) -> int:
    problems = check_repository(root)
    for problem in problems:
        print(f"privacy manifest: {problem}", file=sys.stderr)
    if not problems:
        print(f"privacy manifests ok ({len(TARGETS)} targets)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
