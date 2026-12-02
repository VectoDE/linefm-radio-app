"""Unit tests for tool/check_build_logs.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import datetime as dt
import importlib.util
import io
import json
import re
import runpy
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_build_logs", ROOT / "tool/check_build_logs.py")
assert _spec is not None and _spec.loader is not None
cbl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cbl)

TS = "2026-11-25T22:00:22.1234567Z "


def hits(*lines: str, allow: list[dict] | None = None, job: str = "job") -> list[str]:
    return cbl.scan(job, "\n".join(TS + line for line in lines), allow or [])


class RuleTest(unittest.TestCase):
    def assert_caught(self, line: str, rule: str) -> None:
        found = hits(line)
        self.assertEqual(len(found), 1, f"not caught: {line!r}")
        self.assertIn(f"] {rule}:", found[0])

    def test_new_shapes_are_caught(self) -> None:
        cases = {
            "+ ERROR: Failed to check for updates: 400": "prefixed",
            "+ WARNING: something": "prefixed",
            "Use of uninitialized value $LW2::_SSL_LIBRARY in string eq at nikto.pl line 45.": "perl",
            "[WARN] Analyzing `x/package-lock.json` - however, node_modules is missing": "warn",
            "[ERROR] Failed to process CVE-2026-6785": "warn",
            "WARN: low disk": "warn",
            "E: Unable to locate package foo": "apt",
            "W: Some index files failed to download": "apt",
            "npm warn deprecated inflight@1.0.6": "npm",
            "npm error code ERESOLVE": "npm",
            "(node:3120) [DEP0005] DeprecationWarning: Buffer() is deprecated": "warning-mid-line",
            "tool says Warning: disk almost full": "warning-mid-line",
            "/usr/lib/python3.14/tempfile.py:484: ResourceWarning: Implicitly cleaning up <HTTPError 404: 'err'>": "warning-mid-line",
            'time=2026-11-28T11:09:34.396Z level=WARN msg="pid reused" pid=8416 exe=powershell.exe': "structured-log",
            'time=2026-11-28T11:09:34.396Z level=ERROR msg="cannot write"': "structured-log",
            "The option --foo is deprecated and will be removed": "deprecated",
            "1 warning generated.": "xcode-warnings-generated",
            "12 warnings generated.": "xcode-warnings-generated",
            "note: Run script build phase 'Thin Binary' will be run during every build because the option "
            'to run the script phase "Based on dependency analysis" is unchecked. (in target Runner)': "xcode-script-phase",
            "note: Removed stale file '/x/build/ios/Debug-iphonesimulator/Sentry.framework'": "xcode-stale-file",
        }
        for line, rule in cases.items():
            with self.subTest(line=line):
                self.assert_caught(line, rule)

    def test_existing_shapes_still_caught(self) -> None:
        self.assert_caught("##[warning]actions/x has been deprecated", "annotation")
        self.assert_caught("Warning: Missing web-define variables: A", "flutter/gradle")

    def test_clean_lines_pass(self) -> None:
        clean = [
            "Scanned 3 file(s): 0 warning/error line(s), 0 allow-list problem(s).",
            "+ Target IP:          127.0.0.1",
            "+ 45 requests: 0 errors and 1 item reported on the remote host",
            "Compiling lib/main.dart for the Web...",
            "added 120 packages in 3s",
            "error_reporting: enabled",
            '        "markdown": "Some features are deprecated in older runners"',
            '      "message": "ci: warning gate in every workflow: Warning: x is deprecated",',
            '    "message": "fix: Warning: handle ERROR: cases",',
        ]
        self.assertEqual(hits(*clean), [])

    def test_codeql_query_names_with_deprecated_pass(self) -> None:
        self.assertEqual(hits(
            "[153/244] Loaded /q/java-queries/1.12.2/Advisory/Deprecated Code/AvoidDeprecatedCallableAccess.qlx.",
            'Interpreted problem query "Deprecated method or constructor invocation" (java/deprecated-call) at /r.bqrs.',
        ), [])
        self.assert_caught("DEPRECATED: option --x", "deprecated")
        self.assert_caught("The flag was Deprecated in 2.0", "deprecated")

    def test_json_dump_lines_pass_but_real_shapes_still_fail(self) -> None:
        self.assertEqual(hits('  "message": "ci: warning gate in every workflow ...",'), [])
        self.assert_caught("##[warning]\"message\": x", "annotation")
        self.assert_caught("npm warn deprecated \"a\": \"b\"", "npm")
        self.assert_caught("W: \"a\": \"b\"", "apt")

    def test_runner_echo_of_script_source_is_ignored(self) -> None:
        lines = [
            "##[group]Run echo \"::error::no job logs downloaded\"",
            "\x1b[36;1mecho \"::error::no job logs downloaded\"\x1b[0m",
            '##[start-action display=Run echo "::warning::x has been deprecated";id=a]',
            "[command]/usr/bin/apt-get install -y foo",
        ]
        self.assertEqual(hits(*lines), [])

    def test_allow_list_with_job_filter(self) -> None:
        allow = [{"_re": re.compile(r"^WARN: low disk$"), "_job": re.compile("Android")}]
        self.assertEqual(hits("WARN: low disk", allow=allow, job="Android__APK_"), [])
        self.assertEqual(len(hits("WARN: low disk", allow=allow, job="Web")), 1)


class RepositoryAllowListTest(unittest.TestCase):
    LINE = ("Warning: 'no file associated with this alert' is not a valid URI in "
            "'instance.runs[2].results[1].locations[0].physicalLocation.artifactLocation.uri'.")

    def test_scorecard_sarif_uri_warning_is_allowed_for_the_real_job_name(self) -> None:
        allow, problems = cbl.load_allowlist(cbl.DEFAULT_ALLOWLIST)
        self.assertEqual(problems, [])
        self.assertEqual(hits(self.LINE, allow=allow, job="Scorecard-Analyse"), [])
        # Another job (or the file stem of a raw job id) is not covered.
        self.assertEqual(len(hits(self.LINE, allow=allow, job="Android")), 1)


    HARDEN_LINE = "Warning: Could not fetch system log stream: spawnSync /bin/sh ETIMEDOUT"

    def test_harden_runner_log_stream_warning_is_allowed_for_prefixed_macos_jobs(self) -> None:
        allow, problems = cbl.load_allowlist(cbl.DEFAULT_ALLOWLIST)
        self.assertEqual(problems, [])
        # Job log files are named after the full job name, workflow prefix included.
        for job in ("Build___macOS_setup_UI", "Build___macOS_app", "macOS_Gatekeeper__title_bar_and_icon"):
            self.assertEqual(hits(self.HARDEN_LINE, allow=allow, job=job), [], job)
        self.assertEqual(len(hits(self.HARDEN_LINE, allow=allow, job="Build___Windows")), 1)


class AnnotationTest(unittest.TestCase):
    def test_levels(self) -> None:
        text = "\n".join([
            "notice\tSigning skipped: secret missing",
            "warning\tNode.js 20 actions are deprecated",
            "failure\tProcess completed with exit code 1.",
        ])
        found = cbl.scan_annotations("job", text, [])
        self.assertEqual(len(found), 2)
        self.assertIn("annotation-warning", found[0])
        self.assertIn("annotation-failure", found[1])

    def test_allow_list_applies(self) -> None:
        allow = [{"_re": re.compile("Node.js 20"), "_job": None}]
        self.assertEqual(cbl.scan_annotations("job", "warning\tNode.js 20 actions are deprecated", allow), [])


class ConcurrencyCancelTest(unittest.TestCase):
    CANCEL = "Canceling since a higher priority waiting request for snyk-248 exists"

    def test_superseded_run_is_ignored(self) -> None:
        for level in ("failure", "warning"):
            self.assertEqual(cbl.scan_annotations("job", f"{level}	{self.CANCEL}", []), [])

    def test_nothing_broader_is_ignored(self) -> None:
        for message in (
            "Canceling since a higher priority waiting request exists",
            f"Process failed. {self.CANCEL}",
            f"{self.CANCEL} and more",
            "The operation was canceled.",
            "Process completed with exit code 1.",
        ):
            self.assertEqual(len(cbl.scan_annotations("job", f"failure	{message}", [])), 1, message)


class AllowListFileTest(unittest.TestCase):
    def test_repository_allow_list_is_valid(self) -> None:
        _, problems = cbl.load_allowlist(cbl.DEFAULT_ALLOWLIST)
        self.assertEqual(problems, [])

    def load(self, entries) -> tuple[list[dict], list[str]]:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "allow.json"
            path.write_text(json.dumps(entries), encoding="utf-8")
            return cbl.load_allowlist(path)

    def test_missing_file_means_empty_allow_list(self) -> None:
        self.assertEqual(cbl.load_allowlist(Path("does-not-exist.json")), ([], []))

    def test_active_entry_is_compiled(self) -> None:
        future = (dt.date.today() + dt.timedelta(days=30)).isoformat()
        active, problems = self.load([
            {"pattern": "^x$", "expires": future, "reason": "r", "job": "Web"},
            {"pattern": "^y$", "expires": future, "reason": "r"},
        ])
        self.assertEqual(problems, [])
        self.assertEqual([e["pattern"] for e in active], ["^x$", "^y$"])
        self.assertTrue(active[0]["_job"].search("Web"))
        self.assertIsNone(active[1]["_job"])

    def test_expired_entry_is_a_problem_and_not_active(self) -> None:
        past = (dt.date.today() - dt.timedelta(days=1)).isoformat()
        active, problems = self.load([{"pattern": "^x$", "expires": past, "reason": "why"}])
        self.assertEqual(active, [])
        self.assertEqual(len(problems), 1)
        self.assertIn(f"expired on {past}", problems[0])
        self.assertIn("(why)", problems[0])

    def test_incomplete_entries_are_reported_without_crashing(self) -> None:
        future = (dt.date.today() + dt.timedelta(days=30)).isoformat()
        active, problems = self.load([
            {"pattern": "^x$", "reason": "r"},
            {"expires": future, "reason": "r"},
            {"pattern": "^x$", "expires": future},
        ])
        self.assertEqual(active, [])
        self.assertEqual([p.split(":")[0] for p in problems], [
            "allow-list entry without expires",
            "allow-list entry without pattern",
            "allow-list entry without reason",
        ])


class MainTest(unittest.TestCase):
    def run_main(self, args: list[str]) -> tuple[int, str]:
        out = io.StringIO()
        with mock.patch.object(sys, "argv", ["check_build_logs.py", *args]), redirect_stdout(out):
            return cbl.main(), out.getvalue()

    def write(self, root: Path, name: str, text: str) -> str:
        path = root / name
        path.write_text(text, encoding="utf-8")
        return str(path)

    def test_clean_log_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            log = self.write(Path(tmp), "build.log", TS + "all good\n")
            code, out = self.run_main([log, "--allowlist", str(Path(tmp) / "none.json")])
        self.assertEqual(code, 0)
        self.assertIn("Scanned 1 file(s): 0 warning/error line(s), 0 allow-list problem(s).", out)

    def test_log_and_annotation_hits_fail(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            log = self.write(root, "build.log", TS + "WARN: low disk\n")
            ann = self.write(root, "build.annotations", "warning\tNode.js 20 is deprecated\nnotice\tfine\n")
            code, out = self.run_main([log, ann, "--allowlist", str(root / "none.json")])
        self.assertEqual(code, 1)
        self.assertIn("[build] warn: WARN: low disk", out)
        self.assertIn("[build] annotation-warning: Node.js 20 is deprecated", out)
        self.assertIn("Scanned 2 file(s): 2 warning/error line(s)", out)

    def test_allow_list_problem_fails_with_error_annotation(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            log = self.write(root, "build.log", "fine\n")
            allow = self.write(root, "allow.json", json.dumps(
                [{"pattern": "x", "expires": "2000-01-01", "reason": "old"}]))
            code, out = self.run_main([log, "--allowlist", allow])
        self.assertEqual(code, 1)
        self.assertIn("::error::allow-list entry expired on 2000-01-01", out)
        self.assertIn("1 allow-list problem(s)", out)

    def test_no_files_is_a_usage_error(self) -> None:
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as raised:
            self.run_main([])
        self.assertEqual(raised.exception.code, 2)

    def test_script_entry_point_exits_with_main_status(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            log = self.write(Path(tmp), "build.log", "fine\n")
            with mock.patch.object(sys, "argv", ["check_build_logs.py", log]), \
                    redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as raised:
                    runpy.run_path(str(ROOT / "tool/check_build_logs.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
