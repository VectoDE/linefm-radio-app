#!/usr/bin/env python3
"""Prepare the Flatpak source manifest for flatpak-flutter.

  python3 -I tool/flathub_manifest.py --out DIR --commit SHA [--tag vX.Y.Z]

Copies packaging/flathub/flatpak-flutter.yml to DIR and pins the app source
(the line marked "# release-tag") to the given commit, plus the tag for a
release. Fails when the Flutter tag (line marked "# flutter-version") differs
from .fvmrc, so the Flatpak build uses the same SDK as every other build.

Standard library only.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "packaging/flathub/flatpak-flutter.yml"
FVMRC = ROOT / ".fvmrc"

TAG_LINE = re.compile(r"^(?P<indent>[ \t]*)tag: \S+ # release-tag[ \t]*$", re.MULTILINE)
FLUTTER_LINE = re.compile(r"^[ \t]*tag: (?P<version>\S+) # flutter-version[ \t]*$", re.MULTILINE)
SHA = re.compile(r"^[0-9a-f]{40}$")
VERSION_TAG = re.compile(r"^v[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$")


class ManifestError(Exception):
    pass


def flutter_version(fvmrc: str) -> str:
    version = json.loads(fvmrc).get("flutter")
    if not isinstance(version, str) or not version:
        raise ManifestError("no Flutter version in .fvmrc")
    return version


def prepare(text: str, fvmrc: str, commit: str, tag: str | None = None) -> str:
    if not SHA.match(commit):
        raise ManifestError(f"not a full commit SHA: {commit!r}")
    if tag is not None and not VERSION_TAG.match(tag):
        raise ManifestError(f"not a version tag: {tag!r}")
    flutter = FLUTTER_LINE.findall(text)
    if len(flutter) != 1:
        raise ManifestError("expected exactly one line marked '# flutter-version'")
    expected = flutter_version(fvmrc)
    if flutter[0] != expected:
        raise ManifestError(f"Flutter {flutter[0]} in the manifest, {expected} in .fvmrc")
    if len(TAG_LINE.findall(text)) != 1:
        raise ManifestError("expected exactly one line marked '# release-tag'")

    def pin(match: re.Match[str]) -> str:
        indent = match.group("indent")
        lines = [f"{indent}tag: {tag}"] if tag else []
        lines.append(f"{indent}commit: {commit}")
        return "\n".join(lines)

    text = TAG_LINE.sub(pin, text)
    if tag:
        # Release: the version comes from the tag (pubspec.yaml keeps 0.0.0-dev).
        build = "flutter build linux --release"
        if text.count(build) != 1:
            raise ManifestError("expected exactly one 'flutter build linux --release' command")
        text = text.replace(build, f"{build} --build-name={tag[1:]}")
    return text


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Prepare the Flatpak source manifest for flatpak-flutter.")
    parser.add_argument("--out", required=True, type=Path, help="output folder")
    parser.add_argument("--commit", required=True, help="full commit SHA of the app source")
    parser.add_argument("--tag", help="release tag (vX.Y.Z), omitted for proposed changes")
    args = parser.parse_args(argv)
    try:
        text = prepare(
            SOURCE.read_text(encoding="utf-8"),
            FVMRC.read_text(encoding="utf-8"),
            args.commit,
            args.tag,
        )
    except ManifestError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    args.out.mkdir(parents=True, exist_ok=True)
    out = args.out / SOURCE.name
    out.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
