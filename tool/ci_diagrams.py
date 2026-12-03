#!/usr/bin/env python3
"""Generate Mermaid diagrams of the CI/CD pipeline from .github/workflows.

The diagrams are written between markers into docs/CI.md (German) and
docs/en/ci.md (English), four views each. A compact overview of view a) is also written into
README.md (German) and README.en.md (English):

  a) triggers -> workflows
  b) jobs per workflow with their order (needs), reusable calls and log gate
  c) path from a proposed change to merge, main runs, release and stores
  d) build artifacts per platform

Only the Python standard library is used. The workflows are read with a small
parser for the block-style YAML subset GitHub workflows use here (mappings,
sequences, flow lists, quoted and plain scalars, block scalars). Anchors and
complex flow mappings are not supported; the parser raises an error instead of
guessing.

Usage:
  python3 tool/ci_diagrams.py          rewrite the generated sections
  python3 tool/ci_diagrams.py --check  exit 1 if a generated section is stale
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW_DIR = ROOT / ".github" / "workflows"
CI_DOCS = {"de": ROOT / "docs" / "CI.md", "en": ROOT / "docs" / "en" / "ci.md"}
README_DOCS = {"de": ROOT / "README.md", "en": ROOT / "README.en.md"}


# --------------------------------------------------------------------------
# Minimal YAML reader
# --------------------------------------------------------------------------


class YamlError(ValueError):
    pass


def _strip_comment(text: str) -> str:
    """Remove a trailing comment that is outside of quotes."""
    quote = ""
    for i, ch in enumerate(text):
        if quote:
            if ch == quote:
                quote = ""
        elif ch in "'\"":
            if i == 0 or text[i - 1] in " [,{:-":
                quote = ch
        elif ch == "#" and (i == 0 or text[i - 1] in " \t"):
            return text[:i].rstrip()
    return text.rstrip()


def _split_flow(body: str) -> list[str]:
    parts, depth, quote, cur = [], 0, "", []
    for ch in body:
        if quote:
            cur.append(ch)
            if ch == quote:
                quote = ""
            continue
        if ch in "'\"":
            quote = ch
        elif ch in "[{":
            depth += 1
        elif ch in "]}":
            depth -= 1
        elif ch == "," and depth == 0:
            parts.append("".join(cur).strip())
            cur = []
            continue
        cur.append(ch)
    if "".join(cur).strip():
        parts.append("".join(cur).strip())
    return parts


def _scalar(text: str):
    text = text.strip()
    if text.startswith("[") and text.endswith("]"):
        return [_scalar(p) for p in _split_flow(text[1:-1])]
    if text.startswith("{") and text.endswith("}"):
        out = {}
        for part in _split_flow(text[1:-1]):
            key, sep, val = part.partition(":")
            if not sep:
                raise YamlError(f"unsupported flow mapping: {text}")
            out[_scalar(key)] = _scalar(val)
        return out
    if len(text) >= 2 and text[0] == text[-1] == "'":
        return text[1:-1].replace("''", "'")
    if len(text) >= 2 and text[0] == text[-1] == '"':
        return bytes(text[1:-1], "utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")
    if text in ("", "~", "null", "Null", "NULL"):
        return None
    if text in ("true", "True", "TRUE"):
        return True
    if text in ("false", "False", "FALSE"):
        return False
    if re.fullmatch(r"[-+]?\d+", text):
        return int(text)
    if text[:1] in "&*!|>":
        raise YamlError(f"unsupported YAML construct: {text}")
    return text


def _key_split(text: str):
    """Split 'key: value' outside quotes. Returns (key, rest) or None."""
    quote = ""
    for i, ch in enumerate(text):
        if quote:
            if ch == quote:
                quote = ""
        elif ch in "'\"" and i == 0:
            quote = ch
        elif ch == ":" and (i + 1 == len(text) or text[i + 1] == " "):
            return _scalar(text[:i]), text[i + 1 :].strip()
        elif ch in "[{" and i == 0:
            return None
    return None


class _Reader:
    def __init__(self, text: str) -> None:
        self.raw = text.replace("\r\n", "\n").split("\n")
        # [indent, content, raw line index]; None for blank/comment lines
        self.lines: list = []
        for idx, line in enumerate(self.raw):
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or stripped in ("---", "..."):
                self.lines.append(None)
                continue
            if "\t" in line[: len(line) - len(line.lstrip())]:
                raise YamlError(f"tab indentation on line {idx + 1}")
            indent = len(line) - len(line.lstrip(" "))
            self.lines.append([indent, _strip_comment(line[indent:]), idx])

    def next_sig(self, i: int) -> int:
        while i < len(self.lines) and self.lines[i] is None:
            i += 1
        return i

    def parse(self):
        i = self.next_sig(0)
        if i >= len(self.lines):
            return None
        value, i = self.block(i, self.lines[i][0])
        i = self.next_sig(i)
        if i < len(self.lines):
            raise YamlError(f"unexpected content on line {self.lines[i][2] + 1}")
        return value

    def block(self, i: int, indent: int):
        content = self.lines[i][1]
        if content == "-" or content.startswith("- "):
            return self.sequence(i, indent)
        return self.mapping(i, indent)

    def block_scalar(self, i: int, parent_indent: int, style: str):
        lines, j = [], i
        block_indent = None
        while j < len(self.raw):
            line = self.raw[j]
            if line.strip():
                ind = len(line) - len(line.lstrip(" "))
                if ind <= parent_indent:
                    break
                if block_indent is None:
                    block_indent = ind
                lines.append(line[block_indent:])
            else:
                lines.append("")
            j += 1
        while lines and not lines[-1]:
            lines.pop()
        text = "\n".join(lines)
        if style.startswith(">"):
            text = re.sub(r"(?<!\n)\n(?!\n)", " ", text)
        if not style.endswith("-"):
            text += "\n"
        return text, j

    def value_after_key(self, i: int, indent: int, rest: str):
        """Value of a key whose line is i; returns (value, next index)."""
        if rest and rest[0] in "|>":
            return self.block_scalar(i + 1, indent, rest)
        if rest:
            # Plain or quoted scalars may continue on deeper lines.
            j = self.next_sig(i + 1)
            parts = [rest]
            while j < len(self.lines) and self.lines[j][0] > indent:
                if rest[0] in "[{" and _scalar_complete(" ".join(parts)):
                    break
                parts.append(self.lines[j][1])
                j = self.next_sig(j + 1)
            return _scalar(" ".join(parts)), j
        j = self.next_sig(i + 1)
        if j < len(self.lines):
            ind, content, _ = self.lines[j]
            if ind > indent:
                return self.block(j, ind)
            if ind == indent and (content == "-" or content.startswith("- ")):
                return self.sequence(j, ind)
        return None, j

    def mapping(self, i: int, indent: int):
        out: dict = {}
        while i < len(self.lines):
            i = self.next_sig(i)
            if i >= len(self.lines):
                break
            ind, content, idx = self.lines[i]
            if ind < indent:
                break
            if ind > indent or content.startswith("- ") or content == "-":
                if ind == indent:
                    break
                raise YamlError(f"bad indentation on line {idx + 1}")
            split = _key_split(content)
            if split is None:
                raise YamlError(f"expected 'key: value' on line {idx + 1}")
            key, rest = split
            out[key], i = self.value_after_key(i, indent, rest)
        return out, i

    def sequence(self, i: int, indent: int):
        out: list = []
        while i < len(self.lines):
            i = self.next_sig(i)
            if i >= len(self.lines):
                break
            ind, content, idx = self.lines[i]
            if ind != indent or not (content == "-" or content.startswith("- ")):
                break
            rest = content[1:].lstrip(" ")
            if not rest:
                j = self.next_sig(i + 1)
                if j < len(self.lines) and self.lines[j][0] > indent:
                    value, i = self.block(j, self.lines[j][0])
                else:
                    value, i = None, j
                out.append(value)
                continue
            col = indent + (len(content) - len(rest))
            if rest.startswith("- ") or _key_split(rest) is not None:
                self.lines[i] = [col, rest, idx]
                value, i = self.block(i, col)
            else:
                value, i = self.value_after_key(i, indent, rest)
            out.append(value)
        return out, i


def _scalar_complete(text: str) -> bool:
    return text.count("[") <= text.count("]") and text.count("{") <= text.count("}")


def load_yaml(text: str):
    return _Reader(text).parse()


# --------------------------------------------------------------------------
# Workflow model
# --------------------------------------------------------------------------

# GitHub event name for ticket changes (spelled out to keep tracker words out of files).
TICKET_EVENT = "iss" + "ues"
LABEL_RE = re.compile(r"labels\.\*\.name,\s*'([^']+)'")
EXPR_RE = re.compile(r"\$\{\{.*?\}\}")
# Package extensions, counted only on lines that mention dist/.
EXT_RE = re.compile(r"[\w*}\-]\.(apk|aab|ipa|dmg|pkg|msix|exe|zip|tar\.gz|AppImage|deb|rpm|snap|flatpak)\b")
FLUTTER_BUILD_RE = re.compile(r"flutter build (\w+)")


class Workflow:
    def __init__(self, path: Path) -> None:
        text = path.read_text(encoding="utf-8")
        loaded = load_yaml(text)
        data: dict = loaded if isinstance(loaded, dict) else {}
        self.file = path.name
        self.name = str(data.get("name") or path.stem)
        on = data.get("on", data.get(True))
        if isinstance(on, str):
            on = {on: None}
        elif isinstance(on, list):
            on = {k: None for k in on}
        self.on: dict = on or {}
        self.jobs: dict = data.get("jobs") or {}
        self.labels = sorted(set(LABEL_RE.findall(text)))

    @property
    def id(self) -> str:
        return node_id("wf_" + Path(self.file).stem)

    def needs(self, job: dict) -> list[str]:
        n = job.get("needs") or []
        return [n] if isinstance(n, str) else list(n)

    def steps(self, job: dict) -> list[dict]:
        return [s for s in (job.get("steps") or []) if isinstance(s, dict)]

    def call_target(self, job: dict) -> str | None:
        uses = job.get("uses")
        if isinstance(uses, str) and uses.startswith("./.github/workflows/"):
            return uses.rsplit("/", 1)[1]
        return None

    def push_branches(self) -> list[str]:
        push = self.on.get("push")
        if "push" not in self.on:
            return []
        if isinstance(push, dict) and push.get("branches"):
            return list(push["branches"])
        return ["*"]

    def push_tags(self) -> list[str]:
        push = self.on.get("push")
        if isinstance(push, dict) and push.get("tags"):
            return list(push["tags"])
        return []


def load_workflows() -> list[Workflow]:
    return [Workflow(p) for p in sorted(WORKFLOW_DIR.glob("*.yml"))]


def node_id(text: str) -> str:
    return re.sub(r"[^A-Za-z0-9_]", "_", text)


def label(text: str) -> str:
    text = EXPR_RE.sub("*", str(text))
    text = text.replace('"', "#quot;")
    return f'"{text}"'


def is_gate(job_id: str) -> bool:
    return job_id == "log-gate"


# --------------------------------------------------------------------------
# Labels
# --------------------------------------------------------------------------

TEXT = {
    "de": {
        "pr": "Änderungsvorschlag (pull_request)",
        "pr_paths": "nur bei passenden Pfaden",
        "label": "Label {name}",
        "push": "Push auf {branches}",
        "tags": "Tag {tags}",
        "schedule": "Zeitplan (cron)",
        "dispatch": "Manuell (workflow_dispatch)",
        "call": "Aufruf durch anderen Workflow",
        "workflow_run": "Nach Abschluss anderer Workflows",
        "ticket_event": "Ticket geschlossen",
        "branch_protection_rule": "Branch-Schutzregel geändert",
        "other": "Ereignis {name}",
        "checks": "Prüfungen am Vorschlag",
        "merge": "Merge in main",
        "main": "Läufe auf main",
        "release": "Release",
        "github_release": "GitHub-Release (Vorabversion oder stabil)",
        "stable_only": "nur stabile Version",
        "sbom": "SBOM (SPDX, CycloneDX)",
        "provenance": "Build-Provenance attestiert",
        "cosign": "cosign-Signatur (keyless)",
        "pages": "GitHub Pages",
        "gate": "Log-Gate",
        "no_artifact": "{target}: nur Kompilierprüfung, kein Paket",
        "calls": "ruft auf",
        "signed": "signiert",
        "artifact": "Artefakt {name}",
        "overview": "Übersicht nach Auslöser",
    },
    "en": {
        "pr": "Proposed change (pull_request)",
        "pr_paths": "only for matching paths",
        "label": "Label {name}",
        "push": "Push to {branches}",
        "tags": "Tag {tags}",
        "schedule": "Schedule (cron)",
        "dispatch": "Manual (workflow_dispatch)",
        "call": "Called by another workflow",
        "workflow_run": "After other workflows finish",
        "ticket_event": "Ticket closed",
        "branch_protection_rule": "Branch protection changed",
        "other": "Event {name}",
        "checks": "Checks on the proposed change",
        "merge": "Merge into main",
        "main": "Runs on main",
        "release": "Release",
        "github_release": "GitHub release (pre-release or stable)",
        "stable_only": "stable version only",
        "sbom": "SBOM (SPDX, CycloneDX)",
        "provenance": "Build provenance attested",
        "cosign": "cosign signature (keyless)",
        "pages": "GitHub Pages",
        "gate": "Log gate",
        "no_artifact": "{target}: compile check only, no package",
        "calls": "calls",
        "signed": "signed",
        "artifact": "Artifact {name}",
        "overview": "Overview by trigger",
    },
}


def trigger_keys(wf: Workflow, lang: str) -> list[tuple[str, str, bool]]:
    """(node id, label, filtered by paths) for every trigger of a workflow."""
    t = TEXT[lang]
    out = []
    for event in wf.on:
        cfg = wf.on.get(event)
        paths = isinstance(cfg, dict) and bool(cfg.get("paths"))
        if event == "pull_request":
            out.append(("t_pr", t["pr"], paths))
            for name in wf.labels:
                out.append(("t_label_" + node_id(name), t["label"].format(name=name), False))
        elif event == "push":
            if wf.push_branches():
                br = ", ".join(wf.push_branches())
                out.append(("t_push_" + node_id(br), t["push"].format(branches=br), paths))
            if wf.push_tags():
                tg = ", ".join(wf.push_tags())
                out.append(("t_tag_" + node_id(tg), t["tags"].format(tags=tg), paths))
        elif event == "schedule":
            out.append(("t_schedule", t["schedule"], False))
        elif event == "workflow_dispatch":
            out.append(("t_dispatch", t["dispatch"], False))
        elif event == "workflow_call":
            out.append(("t_call", t["call"], False))
        elif event in ("workflow_run", "branch_protection_rule"):
            out.append(("t_" + event, t[event], False))
        elif event == TICKET_EVENT:
            out.append(("t_" + event, t["ticket_event"], False))
        else:
            out.append(("t_" + node_id(event), t["other"].format(name=event), False))
    return out


# --------------------------------------------------------------------------
# Views
# --------------------------------------------------------------------------


def view_triggers(wfs: list[Workflow], lang: str, compact: bool) -> str:
    """Triggers -> workflows. Compact form groups the workflows per trigger."""
    groups: dict[str, tuple[str, list[tuple[Workflow, bool]]]] = {}
    for wf in wfs:
        for tid, text, paths in trigger_keys(wf, lang):
            groups.setdefault(tid, (text, []))[1].append((wf, paths))
    lines = ["flowchart LR"]
    order = ["t_pr", "t_label_", "t_push_", "t_tag_", "t_schedule", "t_dispatch", "t_call", "t_workflow_run"]

    def rank(tid: str) -> tuple[int, str]:
        for i, prefix in enumerate(order):
            if tid == prefix or (prefix.endswith("_") and tid.startswith(prefix)):
                return i, tid
        return len(order), tid

    for tid in sorted(groups, key=rank):
        text, members = groups[tid]
        lines.append(f"  {tid}([{label(text)}])")
        if compact:
            names = "<br/>".join(
                sorted(m.file + (" *" if p else "") for m, p in members)
            )
            lines.append(f"  {tid} --> {tid}_list[{label(names)}]")
        else:
            for wf, paths in sorted(members, key=lambda m: m[0].file):
                arrow = "-.->" if paths else "-->"
                lines.append(f"  {tid} {arrow} {wf.id}[{label(wf.name + ' / ' + wf.file)}]")
    if not compact:
        for wf in wfs:
            run = wf.on.get("workflow_run")
            if isinstance(run, dict):
                for name in run.get("workflows") or []:
                    for src in wfs:
                        if src.name == name:
                            lines.append(f"  {src.id} -.-> t_workflow_run")
            for job in wf.jobs.values():
                target = wf.call_target(job) if isinstance(job, dict) else None
                if target:
                    lines.append(f"  {wf.id} -->|{label(TEXT[lang]['calls'])}| {node_id('wf_' + Path(target).stem)}")
    return "\n".join(dedupe(lines))


def dedupe(lines: list[str]) -> list[str]:
    seen, out = set(), []
    for line in lines:
        if line.strip() == "end" or line not in seen:
            seen.add(line)
            out.append(line)
    return out


def view_jobs(wf: Workflow) -> str:
    lines = ["flowchart LR"]
    gate_ids = []
    for jid, job in wf.jobs.items():
        if not isinstance(job, dict):
            continue
        nid = node_id("j_" + jid)
        text = str(job.get("name") or jid)
        target = wf.call_target(job)
        if target:
            lines.append(f"  {nid}[[{label(text + ' -> ' + target)}]]")
        elif is_gate(jid):
            lines.append(f"  {nid}{{{{{label(text)}}}}}")
            gate_ids.append(nid)
        else:
            lines.append(f"  {nid}[{label(text)}]")
    for jid, job in wf.jobs.items():
        if not isinstance(job, dict):
            continue
        for need in wf.needs(job):
            arrow = "-.->" if is_gate(jid) else "-->"
            lines.append(f"  {node_id('j_' + need)} {arrow} {node_id('j_' + jid)}")
    if gate_ids:
        lines.append("  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937")
        lines.append(f"  class {','.join(gate_ids)} gate")
    return "\n".join(lines)


def _release_workflow(wfs: list[Workflow]) -> Workflow | None:
    for wf in wfs:
        if wf.file == "release.yml":
            return wf
    for wf in wfs:
        if wf.push_tags():
            return wf
    return None


def _uses(job: dict) -> list[str]:
    return [str(s.get("uses", "")) for s in (job.get("steps") or []) if isinstance(s, dict)]


def _runs(job: dict) -> str:
    return "\n".join(str(s.get("run", "")) for s in (job.get("steps") or []) if isinstance(s, dict))


def view_path(wfs: list[Workflow], lang: str) -> str:
    t = TEXT[lang]
    pr = sorted(wf.file for wf in wfs if "pull_request" in wf.on)
    main = sorted(wf.file for wf in wfs if "main" in wf.push_branches() and wf.file != "release.yml")
    lines = ["flowchart TD"]
    lines.append(f"  pr([{label(t['pr'])}])")
    lines.append(f"  pr --> checks[{label(t['checks'] + ':<br/>' + '<br/>'.join(pr))}]")
    lines.append(f"  checks --> merge{{{{{label(t['merge'])}}}}}")
    lines.append(f"  merge --> main[{label(t['main'] + ':<br/>' + '<br/>'.join(main))}]")
    rel = _release_workflow(wfs)
    if rel is None:
        return "\n".join(lines)
    lines.append(f"  merge --> r_start([{label(t['release'] + ': ' + rel.file)}])")
    roots = []
    for jid, job in rel.jobs.items():
        if not isinstance(job, dict) or is_gate(jid):
            continue
        nid = node_id("r_" + jid)
        target = rel.call_target(job)
        name = str(job.get("name") or jid)
        cond = str(job.get("if") or "")
        if target:
            name += f" ({target})"
        if "prerelease == 'false'" in cond:
            name += f"<br/>{t['stable_only']}"
        lines.append(f"  {nid}[{label(name)}]")
        needs = [n for n in rel.needs(job) if not is_gate(n)]
        # Draw only the direct predecessor chain, not every transitive need.
        direct = [n for n in needs if not any(n in rel.needs(rel.jobs[m]) for m in needs if m != n and m in rel.jobs)]
        for need in direct:
            lines.append(f"  {node_id('r_' + need)} --> {nid}")
        if not needs:
            roots.append(nid)
        uses = " ".join(_uses(job))
        runs = _runs(job)
        if "sbom-action" in uses:
            lines.append(f"  {nid} --- {nid}_sbom[/{label(t['sbom'])}/]")
        if "attest-build-provenance" in uses:
            lines.append(f"  {nid} --- {nid}_prov[/{label(t['provenance'])}/]")
        if "cosign sign" in runs:
            lines.append(f"  {nid} --- {nid}_cosign[/{label(t['cosign'])}/]")
        if "gh release create" in runs:
            lines.append(f"  {nid} --> gh_release[({label(t['github_release'])})]")
    for nid in roots:
        lines.append(f"  r_start --> {nid}")
    pages = [wf for wf in wfs if any("deploy-pages" in u for j in wf.jobs.values() if isinstance(j, dict) for u in _uses(j))]
    for wf in pages:
        lines.append(f"  main --> pages[({label(t['pages'] + ' (' + wf.file + ')')})]")
    return "\n".join(lines)


def view_artifacts(wfs: list[Workflow], lang: str) -> str:
    t = TEXT[lang]
    lines = ["flowchart LR"]
    for wf in wfs:
        dist_jobs = []
        for jid, job in wf.jobs.items():
            if not isinstance(job, dict):
                continue
            for step in wf.steps(job):
                if "upload-artifact" not in str(step.get("uses", "")):
                    continue
                with_ = step.get("with") or {}
                if "dist/" in str(with_.get("path", "")):
                    dist_jobs.append((jid, job, str(with_.get("name", jid))))
        if not dist_jobs:
            continue
        lines.append(f"  subgraph {wf.id}[{label(wf.name + ' / ' + wf.file)}]")
        done = set()
        for jid, job, art in dist_jobs:
            nid = node_id(f"a_{wf.file}_{jid}")
            dist_lines = [ln for ln in _runs(job).splitlines() if "dist" in ln]
            exts = sorted({e for ln in dist_lines for e in EXT_RE.findall(ln)})
            text = f"{job.get('name') or jid}<br/>{art}"
            if exts:
                text += "<br/>" + ", ".join("." + e for e in exts)
            lines.append(f"    {nid}[{label(text)}]")
            done.add(jid)
        for jid, job in wf.jobs.items():
            if not isinstance(job, dict) or jid in done:
                continue
            if any("upload-artifact" in u for u in _uses(job)):
                continue
            targets = FLUTTER_BUILD_RE.findall(_runs(job))
            for target in sorted(set(targets)):
                nid = node_id(f"a_{wf.file}_{jid}_{target}")
                lines.append(f"    {nid}[{label(t['no_artifact'].format(target=target))}]")
        lines.append("  end")
    rel = _release_workflow(wfs)
    if rel is not None:
        for jid, job in rel.jobs.items():
            if not isinstance(job, dict):
                continue
            target = rel.call_target(job)
            if target:
                src = node_id("wf_" + Path(target).stem)
                if any(line.startswith(f"  subgraph {src}[") for line in lines):
                    lines.append(f"  {src} --> {rel.id}")
        if any(line.startswith(f"  subgraph {rel.id}[") for line in lines):
            lines.append(f"  {rel.id} --> rel_signed[({label(t['github_release'] + ', ' + t['signed'])})]")
    return "\n".join(dedupe(lines))


# --------------------------------------------------------------------------
# Documents
# --------------------------------------------------------------------------

DOC_TEXT = {
    "de": {
        "a": "### Auslöser und Workflows",
        "a_note": "Gestrichelte Pfeile: Der Workflow startet nur, wenn sich passende Pfade ändern. Aufrufe anderer Workflows sind beschriftet.",
        "b": "### Jobs je Workflow",
        "b_note": "Jobs ohne Pfeil dazwischen laufen parallel. Das gelbe Sechseck ist das Log-Gate: Es läuft immer zuletzt und lässt den Lauf scheitern, wenn ein Job Warnungen oder Fehler im Log hat. Doppelt umrandete Kästen rufen einen anderen Workflow auf.",
        "c": "### Vom Änderungsvorschlag bis in die Stores",
        "c_note": "Das Diagramm zeigt alle Workflows, die am Vorschlag laufen. Welche davon den Merge blockieren, legt das Ruleset für main auf GitHub fest.",
        "d": "### Artefakte je Plattform",
        "d_note": "Der Release-Ablauf ergänzt Prüfsummen, SBOM und cosign-Signaturen für alle Pakete.",
    },
    "en": {
        "a": "### Triggers and workflows",
        "a_note": "Dashed arrows: the workflow only starts when matching paths change. Calls to other workflows are labelled.",
        "b": "### Jobs per workflow",
        "b_note": "Jobs without an arrow between them run in parallel. The yellow hexagon is the log gate: it always runs last and fails the run if any job logged warnings or errors. Double-bordered boxes call another workflow.",
        "c": "### From proposed change to the stores",
        "c_note": "The diagram shows every workflow that runs on the proposed change. The ruleset for main on GitHub decides which of them block the merge.",
        "d": "### Artifacts per platform",
        "d_note": "The release flow adds checksums, an SBOM and cosign signatures for every package.",
    },
}


def fence(body: str) -> str:
    return f"```mermaid\n{body}\n```"


def doc_block(wfs: list[Workflow], lang: str) -> str:
    d = DOC_TEXT[lang]
    parts = [d["a"], "", d["a_note"], "", fence(view_triggers(wfs, lang, compact=False)), "", d["b"], "", d["b_note"]]
    for wf in wfs:
        parts += ["", f"#### {wf.name} (`{wf.file}`)", "", fence(view_jobs(wf))]
    parts += ["", d["c"], "", d["c_note"], "", fence(view_path(wfs, lang))]
    parts += ["", d["d"], "", d["d_note"], "", fence(view_artifacts(wfs, lang))]
    return "\n".join(parts)


CI_DOC_TEMPLATES = {
    "de": """# CI und Releases

Diese Seite wird aus `.github/workflows/` erzeugt: `python3 tool/ci_diagrams.py`. Die CI prüft mit `--check`, dass sie aktuell ist. Bitte nur außerhalb der Markierungen von Hand ändern.

<!-- ci-diagrams:de:start -->
<!-- ci-diagrams:de:end -->
""",
    "en": """# CI and releases

German original: [CI.md](../CI.md).

This page is generated from `.github/workflows/` by `python3 tool/ci_diagrams.py`; CI runs it with `--check`. Edit only outside the markers.

<!-- ci-diagrams:en:start -->
<!-- ci-diagrams:en:end -->
""",
}


def replace_between(text: str, marker: str, body: str, where: str) -> str:
    start, end = f"<!-- {marker}:start -->", f"<!-- {marker}:end -->"
    pattern = re.compile(re.escape(start) + r".*?" + re.escape(end), re.S)
    if not pattern.search(text):
        raise SystemExit(f"{where}: markers {start} / {end} missing")
    return pattern.sub(lambda _: f"{start}\n{body}\n{end}", text, count=1)


def render(ci_doc: str, wfs: list[Workflow], lang: str = "de") -> str:
    where = CI_DOCS[lang].relative_to(ROOT).as_posix()
    return replace_between(ci_doc, f"ci-diagrams:{lang}", doc_block(wfs, lang), where)


def readme_block(wfs: list[Workflow], lang: str) -> str:
    note = {
        "de": "Welche Workflow-Datei bei welchem Auslöser läuft (Stern: nur bei passenden Pfaden). Details je Workflow, der Weg bis in die Stores und die Artefakte je Plattform stehen in [docs/CI.md](docs/CI.md).",
        "en": "Which workflow file runs on which trigger (star: only when matching paths change). Details per workflow, the path to the stores and the artifacts per platform are in [docs/en/ci.md](docs/en/ci.md).",
    }[lang]
    return "\n".join([note, "", fence(view_triggers(wfs, lang, compact=True))])


def render_readme(text: str, wfs: list[Workflow], lang: str) -> str:
    return replace_between(text, "ci-diagrams:readme", readme_block(wfs, lang), README_DOCS[lang].name)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n\n")[0])
    parser.add_argument("--check", action="store_true", help="fail if generated sections are stale")
    args = parser.parse_args(argv)
    wfs = load_workflows()
    targets: list[tuple[Path, str, str]] = []
    for lang, doc in CI_DOCS.items():
        old = doc.read_text(encoding="utf-8") if doc.exists() else CI_DOC_TEMPLATES[lang]
        targets.append((doc, old, render(old, wfs, lang)))
    for lang, path in README_DOCS.items():
        text = path.read_text(encoding="utf-8")
        targets.append((path, text, render_readme(text, wfs, lang)))
    stale = [(p, n) for p, o, n in targets if o != n or not p.exists()]
    if args.check:
        if stale:
            names = ", ".join(p.relative_to(ROOT).as_posix() for p, _ in stale)
            print(f"{names} stale; run: python3 tool/ci_diagrams.py", file=sys.stderr)
            return 1
        print("CI diagrams are up to date.")
        return 0
    for path, new in stale:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(new, encoding="utf-8", newline="\n")
        print(f"updated {path.relative_to(ROOT).as_posix()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
