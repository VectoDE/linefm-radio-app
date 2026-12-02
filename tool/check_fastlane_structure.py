#!/usr/bin/env python3
"""Offline check of the fastlane deliver setup, so the real run only needs the API key.

Checks without an Apple account:
  * fastlane/Deliverfile never uploads a binary, never submits for review,
    reads the API key path from the environment and holds no key material;
  * fastlane/Fastfile has the iOS and Mac "metadata" lanes;
  * fastlane/metadata/ has copyright.txt and review_information/notes.txt and
    every locale folder the required App Store text files;
  * screenshots under fastlane/screenshots/<locale>/ (if any) have a size
    App Store Connect accepts for 6.9 inch iPhone, 6.5 inch iPhone or
    13 inch iPad, carry no alpha channel and number 1 to 10 per device class
    and locale. A missing screenshots folder is reported as pending, not as
    an error, until the capture job exists.

Sizes, formats (PNG or JPEG, no alpha) and the limit of 10 per device size:
https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
(checked 2026-12-02: 6.9 inch = "iPhone with Dynamic Island (large display)",
6.5 inch = "iPhone with Face ID (large display)", iPad 13 inch).

Usage: python3 -I tool/check_fastlane_structure.py [ROOT]

Standard library only.
"""

from __future__ import annotations

import re
import struct
import sys
from pathlib import Path

LOCALES = ("de-DE", "en-US")
LOCALE_FILES = (
    "name.txt",
    "subtitle.txt",
    "description.txt",
    "keywords.txt",
    "release_notes.txt",
    "privacy_url.txt",
    "support_url.txt",
    "marketing_url.txt",
)
ROOT_FILES = ("copyright.txt", "review_information/notes.txt")

# Accepted portrait sizes (landscape is the same pair swapped).
DEVICE_SIZES: dict[str, tuple[tuple[int, int], ...]] = {
    "iPhone 6.9 inch": ((1320, 2868), (1290, 2796), (1260, 2736)),
    "iPhone 6.5 inch": ((1284, 2778), (1242, 2688)),
    "iPad 13 inch": ((2064, 2752), (2048, 2732)),
}

DELIVER_RULES: tuple[tuple[str, str], ...] = (
    (r"^\s*skip_binary_upload\(true\)", "Deliverfile must set skip_binary_upload(true)"),
    (r"^\s*submit_for_review\(false\)", "Deliverfile must set submit_for_review(false)"),
    (
        r"^\s*run_precheck_before_submit\(true\)",
        "Deliverfile must keep run_precheck_before_submit(true)",
    ),
    (
        r'^\s*api_key_path\(ENV\.fetch\("APP_STORE_CONNECT_API_KEY_PATH"',
        "Deliverfile must read api_key_path from APP_STORE_CONNECT_API_KEY_PATH",
    ),
)
SECRET_MARKERS = ("BEGIN PRIVATE KEY", "issuer_id(", "key_id(", "api_key(")


def png_info(data: bytes) -> tuple[int, int, bool] | None:
    """Width, height and alpha flag of a PNG, or None if it is not one."""
    if len(data) < 26 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return None
    width, height = struct.unpack(">II", data[16:24])
    color_type = data[25]
    return width, height, color_type in (4, 6)


def jpeg_info(data: bytes) -> tuple[int, int, bool] | None:
    """Width, height and alpha flag (always False) of a JPEG, or None."""
    if data[:2] != b"\xff\xd8":
        return None
    pos = 2
    while pos + 9 < len(data):
        if data[pos] != 0xFF:
            return None
        marker = data[pos + 1]
        length = struct.unpack(">H", data[pos + 2 : pos + 4])[0]
        # Start-of-frame markers carry the size; the DHT, JPG and DAC markers do not.
        if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
            height, width = struct.unpack(">HH", data[pos + 5 : pos + 9])
            return width, height, False
        pos += 2 + length
    return None


def image_info(data: bytes) -> tuple[int, int, bool] | None:
    return png_info(data) or jpeg_info(data)


def device_of(width: int, height: int) -> str | None:
    for device, sizes in DEVICE_SIZES.items():
        for w, h in sizes:
            if (width, height) in ((w, h), (h, w)):
                return device
    return None


def check_deliverfile(text: str) -> list[str]:
    problems = [msg for rule, msg in DELIVER_RULES if not re.search(rule, text, re.M)]
    problems += [f"Deliverfile contains key material ({m})" for m in SECRET_MARKERS if m in text]
    return problems


def check_fastfile(text: str) -> list[str]:
    problems: list[str] = []
    for platform in ("ios", "mac"):
        block = re.search(rf"platform :{platform} do(.*?)\nend", text, re.S)
        if block is None or "lane :metadata" not in block.group(1):
            problems.append(f"Fastfile: lane metadata for platform {platform} is missing")
    return problems


def check_metadata(meta: Path) -> list[str]:
    problems = [f"fastlane/metadata/{f} is missing" for f in ROOT_FILES if not (meta / f).is_file()]
    for locale in LOCALES:
        for name in LOCALE_FILES:
            if not (meta / locale / name).is_file():
                problems.append(f"fastlane/metadata/{locale}/{name} is missing")
    return problems


def check_screenshots(shots: Path) -> tuple[list[str], list[str]]:
    """Returns (problems, notes)."""
    if not shots.is_dir():
        return [], ["fastlane/screenshots/ does not exist yet (screenshots pending)"]
    problems: list[str] = []
    notes: list[str] = []
    for locale in LOCALES:
        counts: dict[str, int] = {d: 0 for d in DEVICE_SIZES}
        folder = shots / locale
        files = sorted(folder.glob("*")) if folder.is_dir() else []
        for path in files:
            if not path.is_file():
                continue
            info = image_info(path.read_bytes())
            if info is None:
                problems.append(f"{path.as_posix()}: neither PNG nor JPEG")
                continue
            width, height, alpha = info
            device = device_of(width, height)
            if device is None:
                problems.append(f"{path.as_posix()}: {width}x{height} is no accepted App Store size")
                continue
            if alpha:
                problems.append(f"{path.as_posix()}: has an alpha channel")
            counts[device] += 1
        for device, count in counts.items():
            if count == 0:
                notes.append(f"{locale}: no {device} screenshots yet")
            elif count > 10:
                problems.append(f"{locale}: {count} {device} screenshots, at most 10")
    return problems, notes


def check(root: Path) -> tuple[list[str], list[str]]:
    problems: list[str] = []
    for name, checker in (("Deliverfile", check_deliverfile), ("Fastfile", check_fastfile)):
        path = root / "fastlane" / name
        if not path.is_file():
            problems.append(f"fastlane/{name} is missing")
        else:
            problems += checker(path.read_text(encoding="utf-8"))
    problems += check_metadata(root / "fastlane" / "metadata")
    shot_problems, notes = check_screenshots(root / "fastlane" / "screenshots")
    return problems + shot_problems, notes


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    root = Path(args[0]) if args else Path(".")
    problems, notes = check(root)
    for note in notes:
        print(f"pending: {note}")
    for problem in problems:
        print(f"::error::{problem}")
    if problems:
        return 1
    print("fastlane structure OK.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
