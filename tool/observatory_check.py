"""Scan the live web version with the MDN HTTP Observatory and enforce a minimum score.

Usage:
  python tool/observatory_check.py https://app.example.org [--min-score 100]

The MDN HTTP Observatory (API v2) grades the security headers a host really
sends. A score of 100 or more is grade A+. The scan needs a public host, so
it runs only after a deploy (workflow observatory.yml). Exit code 0 when the
score reaches the minimum, 1 otherwise, 2 on usage or network errors.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from typing import NamedTuple

API = "https://observatory-api.mdn.mozilla.net/api/v2/scan"
_URL = re.compile(r"^https://([A-Za-z0-9.-]+)(:[0-9]+)?/?$")


class Result(NamedTuple):
    grade: str
    score: int
    tests_passed: int
    tests_failed: int
    details_url: str


def host_of(base_url: str) -> str:
    """Host part of an https base URL without path; raises ValueError otherwise."""
    match = _URL.match(base_url.strip())
    if not match:
        raise ValueError(f"expected an https address without a path, found: {base_url}")
    return match.group(1).lower()


def parse(payload: dict[str, object]) -> Result:
    """Turns the API answer into a Result; raises ValueError on an error answer."""
    if "error" in payload and payload["error"]:
        raise ValueError(f"Observatory error: {payload.get('message') or payload['error']}")
    try:
        return Result(
            grade=str(payload["grade"]),
            score=int(payload["score"]),  # type: ignore[arg-type]
            tests_passed=int(payload.get("tests_passed", 0)),  # type: ignore[arg-type]
            tests_failed=int(payload.get("tests_failed", 0)),  # type: ignore[arg-type]
            details_url=str(payload.get("details_url", "")),
        )
    except (KeyError, TypeError, ValueError) as e:
        raise ValueError(f"unexpected Observatory answer: {payload}") from e


def evaluate(result: Result, min_score: int) -> list[str]:
    """Problems found; empty when the result is good enough."""
    problems: list[str] = []
    if result.score < min_score:
        problems.append(f"score {result.score} (grade {result.grade}) is below {min_score}")
    if result.tests_failed:
        problems.append(f"{result.tests_failed} Observatory test(s) failed")
    return problems


def _https_opener() -> urllib.request.OpenerDirector:
    """An opener that only speaks https: every other scheme (file:, ftp:, http:) is refused."""
    opener = urllib.request.OpenerDirector()
    for handler in (
        urllib.request.UnknownHandler(),
        urllib.request.HTTPSHandler(),
        urllib.request.HTTPRedirectHandler(),
        urllib.request.HTTPDefaultErrorHandler(),
        urllib.request.HTTPErrorProcessor(),
    ):
        opener.add_handler(handler)
    return opener


def scan(host: str, timeout: float = 90) -> dict[str, object]:
    url = f"{API}?{urllib.parse.urlencode({'host': host})}"
    request = urllib.request.Request(url, method="POST", headers={"Accept": "application/json"})
    with _https_opener().open(request, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


def summary(host: str, result: Result, problems: list[str]) -> str:
    lines = [
        "## MDN HTTP Observatory",
        "",
        f"- Host: `{host}`",
        f"- Grade: **{result.grade}**, score {result.score}",
        f"- Tests passed: {result.tests_passed}, failed: {result.tests_failed}",
    ]
    if result.details_url:
        lines.append(f"- Details: {result.details_url}")
    lines.append("")
    if problems:
        lines.extend(f"- Problem: {p}" for p in problems)
    else:
        lines.append("Result: OK")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Scan the live web version with the MDN HTTP Observatory.")
    parser.add_argument("base_url")
    parser.add_argument("--min-score", type=int, default=100)
    args = parser.parse_args(argv)
    try:
        host = host_of(args.base_url)
        result = parse(scan(host))
    except (ValueError, urllib.error.URLError, TimeoutError) as e:
        print(f"::error::{e}")
        return 2
    problems = evaluate(result, args.min_score)
    text = summary(host, result, problems)
    print(text)
    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        with open(step_summary, "a", encoding="utf-8") as f:
            f.write(text)
    for p in problems:
        print(f"::error::{p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
