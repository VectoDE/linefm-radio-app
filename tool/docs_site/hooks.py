"""MkDocs hook: links that leave docs/ point to the repository on GitHub.

The Markdown sources link to README files, workflows and config files by
relative path. Inside the repository that works; on the documentation site
those files do not exist, so such links become blob or tree links on GitHub.
"""

from __future__ import annotations

import posixpath
import re
from typing import Any

REPO = "https://github.com/VectoDE/linefm-radio-app"
BRANCH = "main"
LINK = re.compile(r"(?<!\\)(!?\[[^\]]*\]\()([^)\s]+)((?:\s+\"[^\"]*\")?\))")
EXTERNAL = re.compile(r"^(?:[a-z][a-z0-9+.-]*:|#|//)", re.I)


STUB_MARKER = "Verschoben / Moved"


def is_stub(text: str) -> bool:
    """A moved-page stub: short and carrying the marker (same rule as check_docs)."""
    return STUB_MARKER in text and len(text) < 600


def rewrite(markdown: str, src_path: str) -> str:
    """Rewrite relative links whose target lies outside docs/."""
    base = posixpath.dirname("docs/" + src_path)

    def fix(match: re.Match[str]) -> str:
        head, target, tail = match.groups()
        if EXTERNAL.match(target):
            return match.group(0)
        path, sep, anchor = target.partition("#")
        resolved = posixpath.normpath(posixpath.join(base, path))
        # A folder is no page on the site, so folder links go to GitHub as well.
        inside = resolved.startswith("docs/") or resolved == "docs"
        if (inside and not path.endswith("/")) or resolved.startswith(".."):
            return match.group(0)
        kind = "tree" if path.endswith("/") else "blob"
        return f"{head}{REPO}/{kind}/{BRANCH}/{resolved}{sep}{anchor}{tail}"

    return LINK.sub(fix, markdown)


def on_page_markdown(markdown: str, page: Any, config: Any, files: Any) -> str:
    """MkDocs passes all four by keyword, so the names stay; two are unused."""
    del config, files
    return rewrite(markdown, page.file.src_path.replace("\\", "/"))


def on_files(files: Any, config: Any) -> Any:
    """Leave the moved-page stubs out of the site."""
    del config
    for file in list(files):
        if file.src_path.endswith(".md") and is_stub(
            file.content_string if file.content_string is not None else ""
        ):
            files.remove(file)
    return files
