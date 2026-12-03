#!/usr/bin/env python3
"""Duration baseline per workflow and job from real GitHub Actions runs.

Reads the last successful runs of every workflow through the GitHub CLI
(read only), splits them into main (push) and change proposal runs and prints a
Markdown table with the median duration per workflow and job plus the three
slowest steps of each job. Use it before and after a CI speed change and
compare the two tables.

Usage:
  python3 tool/ci/workflow_durations.py [--repo OWNER/NAME] [--runs 10]
      [--workflow NAME ...] [--json out.json]
"""
from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys
from datetime import datetime


def seconds(start: str | None, end: str | None) -> float | None:
    """Duration between two ISO timestamps in seconds, None if incomplete."""
    if not start or not end:
        return None
    fmt = "%Y-%m-%dT%H:%M:%SZ"
    delta = datetime.strptime(end, fmt) - datetime.strptime(start, fmt)
    return max(0.0, delta.total_seconds())


def median(values: list[float]) -> float | None:
    clean = [v for v in values if v is not None]
    return statistics.median(clean) if clean else None


def kind(run: dict) -> str | None:
    """Run category: 'main' for pushes to main, otherwise the change category."""
    if run.get("event") == "pull_request":
        return "pr"
    if run.get("event") == "push" and run.get("head_branch") == "main":
        return "main"
    return None


def summarize(runs: list[dict], jobs_by_run: dict[int, list[dict]]) -> dict:
    """Median durations per workflow, kind and job; slowest steps per job."""
    out: dict = {}
    for run in runs:
        k = kind(run)
        if k is None:
            continue
        wf = out.setdefault(run["name"], {}).setdefault(
            k, {"runs": [], "jobs": {}})
        wf["runs"].append(seconds(run.get("run_started_at"),
                                  run.get("updated_at")))
        for job in jobs_by_run.get(run["id"], []):
            entry = wf["jobs"].setdefault(job["name"],
                                          {"total": [], "steps": {}})
            entry["total"].append(seconds(job.get("started_at"),
                                          job.get("completed_at")))
            for step in job.get("steps") or []:
                entry["steps"].setdefault(step["name"], []).append(
                    seconds(step.get("started_at"), step.get("completed_at")))
    result: dict = {}
    for name, kinds in out.items():
        for k, wf in kinds.items():
            jobs = {}
            for job, entry in wf["jobs"].items():
                steps = {s: median(v) for s, v in entry["steps"].items()}
                slow = sorted(((s, d) for s, d in steps.items() if d),
                              key=lambda x: -x[1])[:3]
                jobs[job] = {"median": median(entry["total"]),
                             "slowest": slow}
            result.setdefault(name, {})[k] = {
                "count": len(wf["runs"]),
                "median": median(wf["runs"]),
                "jobs": jobs,
            }
    return result


def fmt(sec: float | None) -> str:
    if sec is None:
        return "-"
    return f"{sec / 60:.1f} min" if sec >= 60 else f"{sec:.0f} s"


def markdown(summary: dict) -> str:
    lines = ["| Workflow | Runs | Job | Median | Slowest steps |",
             "|---|---|---|---|---|"]
    for name in sorted(summary):
        for k in ("main", "pr"):
            wf = summary[name].get(k)
            if not wf:
                continue
            lines.append(f"| {name} ({k}) | {wf['count']} | (whole run) | "
                         f"{fmt(wf['median'])} | |")
            for job in sorted(wf["jobs"]):
                j = wf["jobs"][job]
                slow = ", ".join(f"{s} {fmt(d)}" for s, d in j["slowest"])
                lines.append(f"| | | {job} | {fmt(j['median'])} | {slow} |")
    return "\n".join(lines) + "\n"


def gh_json(path: str) -> dict:
    res = subprocess.run(["gh", "api", path], check=True,
                         capture_output=True, text=True)
    return json.loads(res.stdout)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=(__doc__ or "").strip().splitlines()[0])
    ap.add_argument("--repo", default="VectoDE/linefm-radio-app")
    ap.add_argument("--runs", type=int, default=10)
    ap.add_argument("--workflow", action="append", default=[])
    ap.add_argument("--json")
    args = ap.parse_args(argv)
    workflows = gh_json(f"repos/{args.repo}/actions/workflows?per_page=100")
    runs: list[dict] = []
    jobs: dict[int, list[dict]] = {}
    for wf in workflows.get("workflows", []):
        if args.workflow and wf["name"] not in args.workflow:
            continue
        for event in ("push", "pull_request"):
            data = gh_json(
                f"repos/{args.repo}/actions/workflows/{wf['id']}/runs"
                f"?status=success&event={event}&per_page={args.runs}")
            for run in data.get("workflow_runs", []):
                if kind(run) is None:
                    continue
                runs.append(run)
                jobs[run["id"]] = gh_json(
                    f"repos/{args.repo}/actions/runs/{run['id']}/jobs"
                    "?per_page=100").get("jobs", [])
    summary = summarize(runs, jobs)
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(summary, fh, indent=2)
    sys.stdout.write(markdown(summary))
    return 0


if __name__ == "__main__":
    sys.exit(main())
