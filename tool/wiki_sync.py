#!/usr/bin/env python3
"""Generate the GitHub wiki from the Markdown files under docs/.

docs/ is the single source; the wiki is output only and is overwritten on every
run. tool/wiki_map.json decides which file becomes which wiki page:

  rules     evaluated for every tracked docs/**/*.md file. A rule has "glob"
            plus either "prefix" and "group" (page name = prefix + file name
            without .md; "index" renames README pages) or "exclude" with a
            reason. Every file must match exactly one rule, and every rule
            must match at least one file.
  moved     {old path: new path} for files that were renamed. The old path
            keeps a short stub that points to the new file; stubs are not
            published. Both paths must be tracked.

Links between mapped pages become wiki links, links to other tracked files
point to the repository on GitHub. Fenced code blocks stay untouched.

Usage:
  python3 tool/wiki_sync.py check              mapping complete? (exit 1 if not)
  python3 tool/wiki_sync.py generate OUT_DIR   write the wiki pages into OUT_DIR
"""
from __future__ import annotations

import json
import posixpath
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent
MAP_FILE = ROOT / "tool" / "wiki_map.json"
REPO_URL = "https://github.com/VectoDE/linefm-radio-app"
BRANCH = "main"
IMAGE_SUFFIXES = (".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp")
LINK = re.compile(r"(!?\[[^\]]*\]\()([^)\s]+)((?:\s+\"[^\"]*\")?\))")
FENCE = re.compile(r"^\s*(```|~~~)")
CODE_SPAN = re.compile(r"(`+)(.+?)\1")


def _outside_code(line: str, transform) -> str:
    """Apply transform only to the parts of a line outside inline code spans."""
    out, pos = [], 0
    for m in CODE_SPAN.finditer(line):
        out.append(transform(line[pos:m.start()]))
        out.append(m.group(0))
        pos = m.end()
    out.append(transform(line[pos:]))
    return "".join(out)
HEADING = re.compile(r"^#\s+(.+?)\s*$", re.MULTILINE)


def glob_regex(glob: str) -> re.Pattern[str]:
    """'*' stays inside one folder, '**' crosses folders."""
    out, i = "", 0
    while i < len(glob):
        if glob.startswith("**", i):
            out, i = out + ".*", i + 2
        elif glob[i] == "*":
            out, i = out + "[^/]*", i + 1
        else:
            out, i = out + re.escape(glob[i]), i + 1
    return re.compile(out)


def git_files() -> list[str]:
    out = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT)
    return [p for p in out.decode("utf-8").split("\0") if p]


def classify(docs: list[str], rules: list[dict]):
    """Return (pages, excluded, problems); pages maps path to (name, group)."""
    pages: dict[str, tuple[str, str]] = {}
    excluded: dict[str, str] = {}
    problems: list[str] = []
    used = [0] * len(rules)
    for path in sorted(docs):
        hits = [i for i, r in enumerate(rules) if glob_regex(r["glob"]).fullmatch(path)]
        if not hits:
            problems.append(f"{path}: not mapped and not excluded in tool/wiki_map.json")
            continue
        if len(hits) > 1:
            problems.append(f"{path}: matches {len(hits)} rules, exactly one allowed")
            continue
        used[hits[0]] += 1
        rule = rules[hits[0]]
        if "exclude" in rule:
            if not rule["exclude"].strip():
                problems.append(f"{rule['glob']}: exclusion needs a reason")
            excluded[path] = rule["exclude"]
            continue
        stem = posixpath.basename(path)[: -len(".md")]
        if stem == "README":
            stem = rule.get("index", "Index")
        pages[path] = (rule["prefix"] + stem, rule["group"])
    for i, rule in enumerate(rules):
        if not used[i]:
            problems.append(f"rule {rule['glob']}: matches no file, remove it")
    seen: dict[str, str] = {}
    for path, (name, _) in pages.items():
        other = seen.setdefault(name.lower(), path)
        if other != path:
            problems.append(f"{path}: page name {name} already used by {other}")
    return pages, excluded, problems


def target_url(resolved: str, tracked: set[str]) -> str | None:
    if resolved in tracked:
        kind = "raw" if resolved.lower().endswith(IMAGE_SUFFIXES) else "blob"
        return f"{REPO_URL}/{kind}/{BRANCH}/{resolved}"
    if any(p.startswith(resolved + "/") for p in tracked):
        return f"{REPO_URL}/tree/{BRANCH}/{resolved}"
    return None


def rewrite(text: str, src: str, pages: dict, tracked: set[str], unresolved: list[str]) -> str:
    def fix(match: re.Match[str]) -> str:
        target = match.group(2)
        if re.match(r"^([a-z][a-z0-9+.-]*:|#|//)", target, re.IGNORECASE):
            return match.group(0)
        path, _, frag = target.partition("#")
        frag = f"#{frag}" if frag else ""
        path = unquote(path)
        base = path[1:] if path.startswith("/") else posixpath.join(posixpath.dirname(src), path)
        resolved = posixpath.normpath(base)
        if resolved in pages:
            new = pages[resolved][0] + frag
        else:
            url = target_url(resolved, tracked)
            if url is None:
                unresolved.append(f"{src}: {target}")
                return match.group(0)
            new = url + frag
        return match.group(1) + new + match.group(3)

    out, fenced = [], False
    for line in text.splitlines():
        if FENCE.match(line):
            fenced = not fenced
        out.append(line if fenced else _outside_code(line, lambda part: LINK.sub(fix, part)))
    return "\n".join(out) + "\n"


def title_of(text: str, fallback: str) -> str:
    found = HEADING.search(text)
    return found.group(1) if found else fallback


def build(rules: list[dict], read, tracked: list[str], moved: dict[str, str] | None = None):
    """Return ({file name: content}, problems) for the whole wiki."""
    moved = moved or {}
    stub_problems: list[str] = []
    for old, new in moved.items():
        if old not in tracked:
            stub_problems.append(f"moved {old}: stub file missing")
        if new not in tracked:
            stub_problems.append(f"moved {old}: target {new} missing")
        elif old in tracked and posixpath.basename(new) not in read(old):
            stub_problems.append(f"moved {old}: stub does not link to {new}")
    docs = [p for p in tracked if p.startswith("docs/") and p.endswith(".md") and p not in moved]
    pages, _, problems = classify(docs, rules)
    problems = stub_problems + problems
    tracked_set = set(tracked)
    unresolved: list[str] = []
    files: dict[str, str] = {}
    titles: dict[str, str] = {}
    for path, (name, _) in pages.items():
        raw = read(path)
        titles[path] = title_of(raw, name)
        banner = (
            f"> Automatisch aus [`{path}`]({REPO_URL}/blob/{BRANCH}/{path}) erzeugt, "
            "Änderungen bitte dort. / Generated from the file above, edit it in the repository.\n\n"
        )
        files[f"{name}.md"] = banner + rewrite(raw, path, pages, tracked_set, unresolved)
    groups: dict[str, list[str]] = {}
    for rule in rules:
        if "group" in rule:
            groups.setdefault(rule["group"], [])
    for path in sorted(pages, key=lambda p: (posixpath.basename(p) != "README.md", p)):
        groups[pages[path][1]].append(f"- [{titles[path]}]({pages[path][0]})")
    body = "\n\n".join(f"## {g}\n\n" + "\n".join(items) for g, items in groups.items() if items)
    files["Home.md"] = (
        "# LINEFM Radio\n\n"
        f"Deutsch und English. Quelle aller Seiten ist der Ordner `docs/` im [Repository]({REPO_URL}); "
        "das Wiki wird nach jedem Merge in `main` automatisch neu erzeugt. / "
        "All pages come from `docs/` in the repository and are regenerated after every merge to `main`.\n\n"
        + body + "\n"
    )
    side = ["**[Home](Home)**"]
    for g, items in groups.items():
        if items:
            side.append(f"**{g}**\n\n" + "\n".join(items))
    files["_Sidebar.md"] = "\n\n".join(side) + "\n"
    problems += [f"unresolved link {u}" for u in unresolved]
    return files, problems


def load_rules() -> list[dict]:
    return json.loads(MAP_FILE.read_text(encoding="utf-8"))["rules"]


def load_moved() -> dict[str, str]:
    return json.loads(MAP_FILE.read_text(encoding="utf-8")).get("moved", {})


def main(argv: list[str]) -> int:
    if not argv or argv[0] not in ("check", "generate") or (argv[0] == "generate" and len(argv) != 2):
        print(__doc__)
        return 2
    files, problems = build(load_rules(), lambda p: (ROOT / p).read_text(encoding="utf-8"), git_files(),
                             load_moved())
    if problems:
        print("\n".join(problems))
        return 1
    if argv[0] == "generate":
        out = Path(argv[1])
        out.mkdir(parents=True, exist_ok=True)
        for name, content in files.items():
            (out / name).write_text(content, encoding="utf-8", newline="\n")
        print(f"{len(files)} wiki files written to {out}")
    else:
        print(f"Wiki mapping complete: {len(files) - 2} pages.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
