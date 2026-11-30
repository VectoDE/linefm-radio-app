#!/usr/bin/env python3
"""Fail on German file names and German code text.

The code base is English: file and folder names, identifiers, comments, test
descriptions and log messages. User-facing texts live in the ARB files, in the
legal and page sources and in the native resource files (strings.xml, de.lproj,
metainfo), which are not scanned. Besides Dart, Python, shell and JavaScript the
native platform code (Kotlin, Gradle, Swift, C/C++, Objective-C and CMake files
under android/, ios/, macos/, linux/ and windows/) is scanned; generated and
third-party files there are excluded. This check reports

  name     a tracked path whose folder or file name contains an umlaut or a
           German word (list below plus the word list of check_english_ci)
  umlaut   an umlaut or sharp s in code outside string literals
  word     a German word in code outside string literals
  test     a German test or group description (first string argument of
           test, testWidgets, group and similar)

String literals are skipped on purpose: tests and fixtures carry German data
such as song titles and the German translations they assert on. A single line
can opt out with the marker "english-code: allow".

Allowed German paths (ALLOWED_PATHS) are content that keeps its German name for
a reason, each with a comment. Stub files left at renamed docs paths come from
the "moved" map in tool/wiki_map.json.

Usage: python3 tool/check_english_code.py   (exit 1 on any finding)
"""
from __future__ import annotations

import importlib.util
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Reuse the word list and patterns of the GitHub Actions check.
_spec = importlib.util.spec_from_file_location("check_english_ci", ROOT / "tool/check_english_ci.py")
assert _spec is not None and _spec.loader is not None
_ci = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_ci)
ALLOWED: re.Pattern[str] = _ci.ALLOWED
GERMAN_WORDS: set[str] = _ci.GERMAN_WORDS
UMLAUT: re.Pattern[str] = _ci.UMLAUT
WORD: re.Pattern[str] = _ci.WORD
ALLOW_MARKER = "english-code: allow"
# Upper-case technical terms that clash with German words (case-sensitive):
# The ASN.1 binary encoding name used for keys and certificates.
TECH_TERMS = re.compile(r"\bDER\b|_der\b|\.der\b")

# Code scanned for German comments and identifiers.
CODE_PREFIXES = ("lib/", "test/", "integration_test/", "tool/")
CODE_SUFFIXES = (".dart", ".py", ".sh", ".ps1", ".mjs", ".js")
CODE_EXCLUDE = re.compile(r"^lib/l10n/")

# Native platform code: comments (// # /* */) and identifiers are checked, the
# double-quoted string literals are skipped like everywhere else.
NATIVE_PREFIXES = ("android/", "ios/", "macos/", "linux/", "windows/")
NATIVE_SUFFIXES = (".kt", ".kts", ".swift", ".cc", ".cpp", ".h", ".m", ".mm")
NATIVE_NAMES = ("CMakeLists.txt",)
# Generated or third-party files (Flutter tool output, CocoaPods, plugin registrants).
NATIVE_EXCLUDE = re.compile(
    r"(?:^|/)(?:Flutter/ephemeral|Pods|\.build|\.gradle|build)/"
    r"|(?:^|/)GeneratedPluginRegistrant\.[^/]+$"
    r"|^(?:windows|linux)/flutter/"
)

# German words that typically show up in file and folder names.
NAME_WORDS = GERMAN_WORDS | {
    "anleitung", "barrierefreiheit", "bauen", "betrieb", "datenschutz",
    "einrichtung", "einstellungen", "entwicklung", "favoriten", "freigabe",
    "impressum", "lizenz", "lizenzen", "pruefung", "sender", "skripte",
    "uebersicht", "verlauf", "vollstaendig", "wecker",
}

# Paths that keep a German name on purpose.
ALLOWED_PATHS = re.compile(
    r"^(?:"
    # Public web paths and their page sources: target names not decided yet.
    r"web/(?:lizenz|barrierefreiheit)/|tool/pages/(?:de|en)/(?:lizenz|barrierefreiheit)\.json$"
    # Store locale folders are named by the store (de-DE).
    r"|fastlane/metadata/de-DE/"
    r")"
)

TEST_CALL = re.compile(
    r"\b(?:test|testWidgets|group|goldenTest|testGoldens|patrolTest|testUsingContext)\s*\(\s*(['\"])(.*?)(?<!\\)\1"
)
STRING = re.compile(r"r?'''.*?'''|r?\"\"\".*?\"\"\"|r?'(?:\\.|[^'\\])*'|r?\"(?:\\.|[^\"\\])*\"")
# Native code only has double-quoted strings; a lone apostrophe in a comment
# ("Flutter's") must not open one.
NATIVE_STRING = re.compile(r'"(?:\\.|[^"\\])*"')
# Multi-line strings are data (templates, page texts).
TRIPLE = re.compile(r"(?s)r?'''.*?'''|r?\"\"\".*?\"\"\"")
# JavaScript regular expression literals match German UI labels verbatim.
JS_REGEX = re.compile(r"([(:,\[=!&|?{;]\s*)/(?:\\.|\[[^\]\n]*\]|[^/\\\n])+/[a-z]*")
# Inline code spans in comments quote files, labels or keys verbatim.
CODE_SPAN = re.compile(r"`[^`\n]*`")


def tracked_files() -> list[str]:
    out = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT)
    return [p for p in out.decode("utf-8").split("\0") if p]


def moved_stubs() -> set[str]:
    data = json.loads((ROOT / "tool/wiki_map.json").read_text(encoding="utf-8"))
    return set(data.get("moved", {}))


def german_words(text: str, words: set[str]) -> list[str]:
    return sorted({w.lower() for w in WORD.findall(text)} & words)


def check_name(path: str) -> list[str]:
    """Findings for one tracked path name."""
    if ALLOWED_PATHS.match(path):
        return []
    if UMLAUT.search(path):
        return [f"{path}: [name umlaut]"]
    # Split camel case and separators so "einrichtung_vollstaendig" is two words.
    spaced = re.sub(r"([a-z])([A-Z])", r"\1 \2", path)
    found = german_words(re.sub(r"[^A-Za-z]+", " ", spaced), NAME_WORDS)
    return [f"{path}: [name {','.join(found)}]"] if found else []


def is_native(path: str) -> bool:
    """True for native platform sources that are scanned (not generated code)."""
    if not path.startswith(NATIVE_PREFIXES) or NATIVE_EXCLUDE.search(path):
        return False
    return path.endswith(NATIVE_SUFFIXES) or path.rsplit("/", 1)[-1] in NATIVE_NAMES


def check_code(path: str, text: str) -> list[str]:
    """Findings for comments, identifiers and test descriptions in one file."""
    found = []
    # Blank multi-line strings but keep the line numbers.
    text = TRIPLE.sub(lambda m: "''" + "\n" * m.group(0).count("\n"), text)
    for number, line in enumerate(text.splitlines(), 1):
        if ALLOW_MARKER in line:
            continue
        for match in TEST_CALL.finditer(line):
            desc = ALLOWED.sub(" ", match.group(2))
            words = german_words(desc, GERMAN_WORDS)
            if UMLAUT.search(desc) or words:
                found.append(f"{path}:{number}: [test] {line.strip()[:120]}")
        code = (NATIVE_STRING if is_native(path) else STRING).sub("''", line)
        if path.endswith((".mjs", ".js")):
            code = JS_REGEX.sub(lambda m: m.group(1) + "/x/", code)
        code = ALLOWED.sub(" ", CODE_SPAN.sub(" ", TECH_TERMS.sub(" ", code)))
        if UMLAUT.search(code):
            found.append(f"{path}:{number}: [umlaut] {line.strip()[:120]}")
            continue
        words = german_words(code, GERMAN_WORDS)
        if words:
            found.append(f"{path}:{number}: [word {','.join(words)}] {line.strip()[:120]}")
    return found


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # type: ignore[union-attr]
    stubs = moved_stubs()
    findings: list[str] = []
    for path in tracked_files():
        if path not in stubs:
            findings.extend(check_name(path))
        scanned = path.startswith(CODE_PREFIXES) and path.endswith(CODE_SUFFIXES)
        if not (scanned and not CODE_EXCLUDE.match(path)) and not is_native(path):
            continue
        try:
            text = (ROOT / path).read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        findings.extend(check_code(path, text))
    if findings:
        print("\n".join(findings))
        print(f"\n{len(findings)} German name or code finding(s).", file=sys.stderr)
        return 1
    print("File names and code are English.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
