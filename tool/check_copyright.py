#!/usr/bin/env python3
"""Fail if a build output does not take its copyright years from one source.

Source: cmake/copyright-first-year.txt (first year; the last year is the build
year). Every build derives "first-build year" from it:
  web      tool/web_postbuild.dart reads the file (no year literal)
  Windows  cmake/copyright.cmake reads the file (no year literal)
  macOS    AppInfo.xcconfig of app and setup UI use $(LF_COPYRIGHT_YEARS),
           written by tool/copyright_xcconfig.dart; the fallback line in the
           xcconfig must equal the first year; every macOS build calls the tool
  LICENSE  stays static on purpose: a copyright notice names the year of first
           publication, so only the first year may stand there and it must match
           the source. A moving end year is not a legal requirement and would
           change the licence text with every build.

Usage: python3 tool/check_copyright.py   (exit 1 on any finding)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "cmake/copyright-first-year.txt"
SOURCE_NAME = "copyright-first-year.txt"
XCCONFIGS = (
    "macos/Runner/Configs/AppInfo.xcconfig",
    "installer/ui/macos/Runner/Configs/AppInfo.xcconfig",
)
YEAR = re.compile(r"\b(?:19|20)\d{2}\b")
LITERAL = re.compile(r"(?:FIRST_YEAR|FirstYear)\W*[=(]?\s*(?:19|20)\d{2}\b")
# Every place that runs `flutter build macos` has to write the years first.
MACOS_BUILDS = (
    ".github/workflows/build.yml",
    ".github/workflows/codeql.yml",
    ".github/workflows/store-apple.yml",
    ".github/workflows/widget-evidence.yml",
    "installer/macos/build.sh",
    "tool/bauen.sh",
)
GENERATOR = "tool/copyright_xcconfig.dart"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def first_year(text):
    year = text.strip()
    return year if re.fullmatch(r"(?:19|20)\d{2}", year) else None


def check_reader(path, text):
    """Source files read the year file and hold no year of their own."""
    found = []
    if SOURCE_NAME not in text:
        found.append(f"{path}: does not read {SOURCE}")
    for line in text.splitlines():
        if line.lstrip().startswith(("#", "//")):
            continue
        if LITERAL.search(line):
            found.append(f"{path}: year literal, read {SOURCE} instead: {line.strip()[:100]}")
    return found


def check_xcconfig(path, text, year):
    found = []
    if "$(LF_COPYRIGHT_YEARS)" not in text:
        found.append(f"{path}: PRODUCT_COPYRIGHT must use $(LF_COPYRIGHT_YEARS)")
    if '#include? "Copyright.xcconfig"' not in text:
        found.append(f'{path}: missing #include? "Copyright.xcconfig"')
    fallback = re.search(r"^LF_COPYRIGHT_YEARS\s*=\s*(\S+)\s*$", text, re.M)
    if not fallback or fallback.group(1) != year:
        found.append(f"{path}: fallback LF_COPYRIGHT_YEARS must be {year}")
    for line in text.splitlines():
        if line.startswith("PRODUCT_COPYRIGHT") and YEAR.search(line):
            found.append(f"{path}: PRODUCT_COPYRIGHT holds a literal year")
    return found


def check_license(text, year):
    lines = [ln for ln in text.splitlines() if ln.startswith("Copyright (c)")]
    if not lines:
        return ["LICENSE: no copyright line"]
    return [f"LICENSE: copyright line must start with {year}: {ln}"
            for ln in lines if not re.match(rf"Copyright \(c\) {year}\b", ln)]


def check_macos_build(path, text):
    if "build macos" not in text or GENERATOR in text:
        return []
    return [f"{path}: flutter build macos without {GENERATOR}"]


def main():
    year = first_year(read(SOURCE))
    if year is None:
        print(f"{SOURCE}: must hold exactly one year", file=sys.stderr)
        return 1
    findings = []
    for path in ("tool/web_postbuild.dart", "cmake/copyright.cmake", GENERATOR):
        findings += check_reader(path, read(path))
    for path in XCCONFIGS:
        findings += check_xcconfig(path, read(path), year)
    findings += check_license(read("LICENSE"), year)
    for path in MACOS_BUILDS:
        findings += check_macos_build(path, read(path))
    if findings:
        print("\n".join(findings))
        print(f"\n{len(findings)} copyright finding(s).", file=sys.stderr)
        return 1
    print(f"Copyright years: one source ({SOURCE}, {year}), all outputs derive from it.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
