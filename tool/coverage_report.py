#!/usr/bin/env python3
"""Coverage evaluation and gate for CI (standard library only).

Usage (in the repository root):

  python3 tool/coverage_report.py --title "Dart lib/" --lcov coverage/lcov.info \\
      [--lcov coverage/lcov.all.info ...] [--prefix installer/ui/] [--scan lib] \\
      [--min 100] --out coverage/report

- Several --lcov files are merged: a later file only adds source files that the
  earlier ones do not contain (base run first, then the import run, then the
  browser run).
- --add files are summed in line by line and branch by branch: runs of the
  same tests with other compile-time defines (--dart-define), whose code is
  dead in the default run.
- Paths are normalized: backslashes (lcov written on Windows) become slashes,
  absolute paths inside the current directory become relative, --prefix is put
  in front of relative paths (for packages measured in their own folder).
- Generated code is excluded, and only that: lib/l10n/gen/ (written by
  "flutter gen-l10n", checked for freshness in the "l10n-check" job; tests for it
  would test the generator, not the app).
- Branch records (BRDA) without a matching line record (DA) are dropped and the
  sums are recomputed, otherwise genhtml aborts ("branchcov but no linecov").
- Writes <out>/lcov.filtered.info, summary.md (table per file), total.txt
  ("lines=NN.NN", "branches=NN.NN" or "branches=n/a") and unmeasured.txt.
- With --min, exit 1 if any file or the total is below that line or branch
  percentage. Files listed in unmeasured.txt do not fail the gate: the import
  run loads every VM-loadable lib file, so a file still missing there has no
  executable line. Browser-only files are the exception; --must-measure
  (a regular expression, e.g. "_web[.]dart$") makes them fail when missing.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

EXCLUDE = re.compile(r"(^|/)lib/l10n/gen/")


@dataclass
class Record:
    """One source file of an lcov file."""

    path: str
    lines: dict[int, int] = field(default_factory=dict)
    # (line, block, branch) -> hits, None when the branch was never evaluated.
    branches: dict[tuple[int, str, str], int | None] = field(default_factory=dict)
    other: list[str] = field(default_factory=list)

    def consistent_branches(self) -> dict[tuple[int, str, str], int | None]:
        """Branches whose line has a record and agrees with them (genhtml rules)."""
        taken: dict[int, int] = {}
        for (ln, _, _), hits in self.branches.items():
            if hits:
                taken[ln] = taken.get(ln, 0) + 1
        kept: dict[tuple[int, str, str], int | None] = {}
        for key, hits in self.branches.items():
            ln = key[0]
            if ln not in self.lines:
                continue
            if (self.lines[ln] > 0) != (taken.get(ln, 0) > 0):
                continue
            kept[key] = hits
        return kept


def normalize(path: str, cwd: str, prefix: str) -> str:
    """Repository-relative path with forward slashes."""
    p = path.strip().replace("\\", "/")
    base = cwd.replace("\\", "/").rstrip("/") + "/"
    if p.lower().startswith(base.lower()):
        return prefix + p[len(base) :]
    if re.match(r"^([A-Za-z]:)?/", p):
        return p
    return prefix + p


def parse(text: str, cwd: str, prefix: str) -> list[Record]:
    records: list[Record] = []
    cur: Record | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if line.startswith("SF:"):
            cur = Record(normalize(line[3:], cwd, prefix))
        elif cur is None:
            continue
        elif line == "end_of_record":
            records.append(cur)
            cur = None
        elif line.startswith("DA:"):
            ln, hits = line[3:].split(",")[:2]
            cur.lines[int(ln)] = cur.lines.get(int(ln), 0) + int(hits)
        elif line.startswith("BRDA:"):
            ln, block, branch, hits = line[5:].split(",")
            cur.branches[(int(ln), block, branch)] = None if hits == "-" else int(hits)
        elif not line.startswith(("LF:", "LH:", "BRF:", "BRH:")) and line:
            cur.other.append(line)
    return records


def merge(texts: list[str], cwd: str, prefix: str) -> list[Record]:
    seen: dict[str, Record] = {}
    for text in texts:
        names_here: set[str] = set()
        for rec in parse(text, cwd, prefix):
            if EXCLUDE.search(rec.path):
                continue
            if rec.path in seen and rec.path not in names_here:
                continue
            names_here.add(rec.path)
            seen[rec.path] = rec
    return [seen[k] for k in sorted(seen)]


def add(records: list[Record], texts: list[str], cwd: str, prefix: str) -> list[Record]:
    """Sum hits of further runs (other --dart-define values) into the records."""
    seen = {r.path: r for r in records}
    for text in texts:
        for rec in parse(text, cwd, prefix):
            if EXCLUDE.search(rec.path):
                continue
            cur = seen.setdefault(rec.path, Record(rec.path, other=rec.other))
            for ln, hits in rec.lines.items():
                cur.lines[ln] = cur.lines.get(ln, 0) + hits
            for key, hits in rec.branches.items():
                old = cur.branches.get(key)
                cur.branches[key] = hits if old is None else old + (hits or 0)
    return [seen[k] for k in sorted(seen)]


def render_lcov(records: list[Record]) -> str:
    out: list[str] = []
    for rec in records:
        out.append("SF:" + rec.path)
        out.extend(rec.other)
        for ln in sorted(rec.lines):
            out.append(f"DA:{ln},{rec.lines[ln]}")
        kept = rec.consistent_branches()
        for (ln, block, branch), hits in sorted(kept.items()):
            out.append(f"BRDA:{ln},{block},{branch},{'-' if hits is None else hits}")
        if kept:
            out.append(f"BRF:{len(kept)}")
            out.append(f"BRH:{sum(1 for h in kept.values() if h)}")
        out.append(f"LF:{len(rec.lines)}")
        out.append(f"LH:{sum(1 for h in rec.lines.values() if h > 0)}")
        out.append("end_of_record")
    return "\n".join(out) + "\n"


def ranges(numbers: list[int], limit: int = 12) -> str:
    parts: list[str] = []
    i = 0
    while i < len(numbers):
        start = end = numbers[i]
        while i + 1 < len(numbers) and numbers[i + 1] == end + 1:
            i += 1
            end = numbers[i]
        parts.append(str(start) if start == end else f"{start}-{end}")
        i += 1
    if len(parts) > limit:
        return ", ".join(parts[:limit]) + f", ... ({len(parts)} ranges)"
    return ", ".join(parts)


def pct(hit: int, found: int) -> float:
    return hit * 100 / found if found else 100.0


@dataclass
class Row:
    path: str
    lh: int
    lf: int
    bh: int
    bf: int
    missing: str


def rows_of(records: list[Record]) -> list[Row]:
    rows: list[Row] = []
    for rec in records:
        kept = rec.consistent_branches()
        miss = sorted(ln for ln, h in rec.lines.items() if h == 0)
        rows.append(
            Row(
                rec.path,
                sum(1 for h in rec.lines.values() if h > 0),
                len(rec.lines),
                sum(1 for h in kept.values() if h),
                len(kept),
                ranges(miss),
            )
        )
    rows.sort(key=lambda r: (pct(r.lh, r.lf), r.path))
    return rows


def scan(directory: str) -> list[str]:
    found: list[str] = []
    for dirpath, _, files in os.walk(directory):
        for name in files:
            rel = os.path.join(dirpath, name).replace("\\", "/")
            if name.endswith(".dart") and not EXCLUDE.search(rel):
                found.append(rel)
    return sorted(found)


def fmt_branches(bh: int, bf: int) -> str:
    return f"{pct(bh, bf):.1f} % ({bh}/{bf})" if bf else "n/a"


def summary(
    title: str, rows: list[Row], unmeasured: list[str], failing: list[Row]
) -> str:
    lf = sum(r.lf for r in rows)
    lh = sum(r.lh for r in rows)
    bf = sum(r.bf for r in rows)
    bh = sum(r.bh for r in rows)
    br = f"{pct(bh, bf):.2f} %" if bf else "n/a"
    out = [
        f"### Coverage {title} (without generated code lib/l10n/gen)",
        "",
        f"**Lines:** {pct(lh, lf):.2f} % ({lh}/{lf}), **Branches:** {br} ({bh}/{bf})",
        "",
        "| File | Lines | Branches | Missing line ranges |",
        "| --- | --- | --- | --- |",
    ]
    for r in rows:
        out.append(
            f"| `{r.path}` | {pct(r.lh, r.lf):.1f} % ({r.lh}/{r.lf}) | "
            f"{fmt_branches(r.bh, r.bf)} | {r.missing or '-'} |"
        )
    if failing:
        out += ["", f"**Below the minimum:** {len(failing)} file(s)"]
    if unmeasured:
        out += [
            "",
            f"**Without measurement data (no executable line or loaded by no run):** {len(unmeasured)}",
            "",
        ]
        out += [f"- `{p}`" for p in unmeasured]
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        description=__doc__.splitlines()[0] if __doc__ else None
    )
    ap.add_argument(
        "--lcov", action="append", required=True, help="lcov file (repeatable)"
    )
    ap.add_argument(
        "--add",
        action="append",
        default=[],
        help="lcov file whose hits are summed in (runs with other compile-time defines)",
    )
    ap.add_argument("--out", required=True, help="output directory")
    ap.add_argument("--title", default="lib/")
    ap.add_argument("--prefix", default="", help="put in front of relative paths")
    ap.add_argument("--scan", help="directory whose .dart files must be measured")
    ap.add_argument(
        "--must-measure",
        help="regex: unmeasured files matching it fail the gate (they have code)",
    )
    ap.add_argument("--min", type=float, help="minimum line and branch percentage")
    args = ap.parse_args(argv)

    cwd = os.getcwd()
    texts: list[str] = []
    for name in [*args.lcov, *args.add]:
        p = Path(name)
        if not p.is_file():
            print(f"::error::lcov file missing: {name}")
            return 1
        texts.append(p.read_text(encoding="utf-8"))
    n = len(args.lcov)
    records = add(merge(texts[:n], cwd, args.prefix), texts[n:], cwd, args.prefix)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "lcov.filtered.info").write_text(render_lcov(records), encoding="utf-8")

    rows = rows_of(records)
    measured = {r.path for r in rows}
    unmeasured = [p for p in scan(args.scan) if p not in measured] if args.scan else []
    failing = (
        [r for r in rows if pct(r.lh, r.lf) < args.min or pct(r.bh, r.bf) < args.min]
        if args.min is not None
        else []
    )
    lf, lh = sum(r.lf for r in rows), sum(r.lh for r in rows)
    bf, bh = sum(r.bf for r in rows), sum(r.bh for r in rows)
    total = f"lines={pct(lh, lf) if lf else 0:.2f}\nbranches=" + (
        f"{pct(bh, bf):.2f}\n" if bf else "n/a\n"
    )
    (out / "total.txt").write_text(total, encoding="utf-8")
    (out / "unmeasured.txt").write_text(
        "".join(p + "\n" for p in unmeasured), encoding="utf-8"
    )
    (out / "summary.md").write_text(
        summary(args.title, rows, unmeasured, failing), encoding="utf-8"
    )
    sys.stdout.write(total)
    forced = (
        [p for p in unmeasured if re.search(args.must_measure, p)]
        if args.must_measure
        else []
    )
    for p in forced:
        print(
            f"::error file={p}::{args.title}: no measurement data for a file with code"
        )
    if forced:
        return 1
    if args.min is not None and (failing or not rows):
        for r in failing:
            print(
                f"::error file={r.path}::{args.title}: lines {pct(r.lh, r.lf):.2f} %, "
                f"branches {pct(r.bh, r.bf):.2f} %, below {args.min:g} % (missing: {r.missing or '-'})"
            )
        if not rows:
            print(f"::error::{args.title}: no measured file")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
