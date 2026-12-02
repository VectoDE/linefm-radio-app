#!/usr/bin/env python3
"""Fail if the documentation has broken links or is incomplete.

Checks (offline, standard library only):
  links     every relative link in the READMEs, the community files, .github/*.md
            and docs/**/*.md points to a file or folder that exists, and an
            anchor into a Markdown file matches one of its headings
  index     every page in docs/de and docs/en is reachable from the README of
            its directory (a page that nobody links is a page nobody finds)
  pairs     a page in docs/de has a page of the same name in docs/en and the
            other way round. A page without a partner must link to the
            document in docs/ that it accompanies (an English companion of a
            German source document), so the gap is visible and intended
  stubs     a moved-page stub must point to a page that exists

Usage: python3 tool/check_docs.py   (exit 1 on any finding)
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

LINK = re.compile(r"(?<!\\)!?\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
HEADING = re.compile(r"^(#{1,6})\s+(.+?)\s*#*\s*$", re.M)
FENCE = re.compile(r"^(```|~~~).*?^\1\s*$", re.M | re.S)
HTML_ANCHOR = re.compile(r"""<a\s+[^>]*\b(?:id|name)=["']([^"']+)["']""")
STUB_MARKER = "Verschoben / Moved"
SKIP_SCHEMES = re.compile(r"^(https?:|mailto:|data:|tel:)")


def strip_code(text: str) -> str:
    """Drop fenced code blocks and inline code, so example links are not checked."""
    text = FENCE.sub("", text)
    return re.sub(r"`[^`\n]*`", "", text)


def slug(heading: str) -> str:
    """GitHub's anchor for a heading: lower case, no punctuation, spaces to dashes."""
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", heading)  # links keep their text
    text = re.sub(r"[`*_~]", "", text).strip().lower()
    text = re.sub(r"[^\w\- ]", "", text, flags=re.UNICODE)
    return text.replace(" ", "-")


def anchors(text: str) -> set[str]:
    """All anchors of a Markdown document, with GitHub's -1, -2 suffixes."""
    found: set[str] = set()
    seen: dict[str, int] = {}
    for match in HEADING.finditer(FENCE.sub("", text)):
        title = match.group(2)
        base = slug(title)
        n = seen.get(base, 0)
        seen[base] = n + 1
        found.add(base if n == 0 else f"{base}-{n}")
    found.update(HTML_ANCHOR.findall(text))
    return found


def markdown_files(root: Path) -> list[Path]:
    files = sorted(root.glob("*.md"))
    files += sorted((root / ".github").glob("*.md"))
    files += sorted((root / "docs").rglob("*.md"))
    return files


def is_stub(text: str) -> bool:
    return STUB_MARKER in text and len(text) < 600


def check_links(root: Path, files: list[Path]) -> list[str]:
    found: list[str] = []
    cache: dict[Path, set[str]] = {}
    for path in files:
        rel = path.relative_to(root).as_posix()
        text = path.read_text(encoding="utf-8")
        for target in LINK.findall(strip_code(text)):
            if SKIP_SCHEMES.match(target):
                continue
            file_part, _, anchor = target.partition("#")
            file_part = file_part.split("?", 1)[0]
            if not file_part:
                dest = path
            else:
                dest = (path.parent / file_part).resolve()
                try:
                    dest.relative_to(root.resolve())
                except ValueError:
                    found.append(f"{rel}: link leaves the repository: {target}")
                    continue
                if not dest.exists():
                    found.append(f"{rel}: broken link: {target}")
                    continue
            if anchor and dest.is_file() and dest.suffix == ".md":
                if dest not in cache:
                    cache[dest] = anchors(dest.read_text(encoding="utf-8"))
                if anchor.lower() not in cache[dest]:
                    found.append(f"{rel}: anchor not found: {target}")
    return found


def check_index(root: Path) -> list[str]:
    found: list[str] = []
    for lang in ("de", "en"):
        folder = root / "docs" / lang
        readme = folder / "README.md"
        if not readme.is_file():
            found.append(f"docs/{lang}/README.md: file is missing")
            continue
        linked = {
            (readme.parent / t.partition("#")[0]).resolve()
            for t in LINK.findall(strip_code(readme.read_text(encoding="utf-8")))
            if not SKIP_SCHEMES.match(t) and t.partition("#")[0]
        }
        for page in sorted(folder.glob("*.md")):
            if page == readme:
                continue
            if is_stub(page.read_text(encoding="utf-8")):
                continue
            if page.resolve() not in linked:
                found.append(f"docs/{lang}/{page.name}: not linked from docs/{lang}/README.md")
    return found


def check_pairs(root: Path) -> list[str]:
    found: list[str] = []
    pages: dict[str, dict[str, Path]] = {"de": {}, "en": {}}
    for lang in pages:
        for page in (root / "docs" / lang).glob("*.md"):
            if page.name != "README.md" and not is_stub(page.read_text(encoding="utf-8")):
                pages[lang][page.name] = page
    for lang, other in (("de", "en"), ("en", "de")):
        for name, page in sorted(pages[lang].items()):
            if name in pages[other]:
                continue
            text = strip_code(page.read_text(encoding="utf-8"))
            companions = [
                t for t in LINK.findall(text)
                if re.match(r"^\.\./(?:operations/)?[^/]+\.md(#.*)?$", t)
            ]
            if not companions:
                found.append(
                    f"docs/{lang}/{name}: no page of that name in docs/{other} and no "
                    "link to a document in docs/ that it accompanies")
    return found


def check_stubs(root: Path) -> list[str]:
    found: list[str] = []
    for lang in ("de", "en"):
        for page in sorted((root / "docs" / lang).glob("*.md")):
            text = page.read_text(encoding="utf-8")
            if not is_stub(text):
                continue
            targets = [t for t in LINK.findall(text) if not SKIP_SCHEMES.match(t)]
            if not targets:
                found.append(f"docs/{lang}/{page.name}: stub without a target")
            for target in targets:
                if not (page.parent / target.partition("#")[0]).is_file():
                    found.append(f"docs/{lang}/{page.name}: stub target is missing: {target}")
    return found


def check(root: Path) -> list[str]:
    return (
        check_links(root, markdown_files(root))
        + check_index(root)
        + check_pairs(root)
        + check_stubs(root)
    )


def main() -> int:
    findings = check(ROOT)
    for line in findings:
        print(line)
    if findings:
        print(f"{len(findings)} finding(s) in the documentation.", file=sys.stderr)
        return 1
    print("Documentation links, index and language pairs are complete.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
