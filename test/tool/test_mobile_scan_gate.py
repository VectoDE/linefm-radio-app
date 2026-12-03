"""Unit tests for tool/ci/mobile_scan_gate.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import datetime as dt
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("mobile_scan_gate", ROOT / "tool/ci/mobile_scan_gate.py")
assert _spec is not None and _spec.loader is not None
gate = importlib.util.module_from_spec(_spec)
sys.modules["mobile_scan_gate"] = gate
_spec.loader.exec_module(gate)

TODAY = dt.date(2026, 12, 2)


class MobileScanGateTest(unittest.TestCase):
    def test_apkleaks_jwt_counts_only_real_token_shape(self) -> None:
        # Dummy token in JWT shape (header, {"sub":"x"}, the word "signature").
        sample = ".".join(["eyJhbGciOiJIUzI1NiJ9", "eyJzdWIiOiJ4In0", "c2lnbmF0dXJl"])
        data = {"results": [{"name": "JSON_Web_Token", "matches": ["version=18.2.0", "1.6.0-beta01", sample]}]}
        found = gate.apkleaks_findings(data)
        self.assertEqual(found, [gate.Finding("apkleaks", f"JSON_Web_Token:{sample}", "medium")])

    def test_mobsf_high_and_warning_block_info_does_not(self) -> None:
        data = {
            "high": [{"title": "Cleartext traffic"}],
            "warning": [{"title": "Weak hash"}],
            "info": [{"title": "Uses SHA-1"}],
            "secure": [{"title": "TLS pinned"}],
        }
        found = gate.mobsf_findings(data)
        self.assertEqual(
            [(f.ident, f.severity) for f in found],
            [("Cleartext traffic", "high"), ("Weak hash", "medium")],
        )

    def test_apkleaks_ignores_informational_patterns(self) -> None:
        data = {
            "package": "de.linefm.app",
            "results": [
                {"name": "LinkFinder", "matches": ["https://example.org"]},
                {"name": "IP_Address", "matches": ["10.0.0.1"]},
                {"name": "Google_API_Key", "matches": ["AIzaX"]},
            ],
        }
        found = gate.apkleaks_findings(data)
        self.assertEqual([f.ident for f in found], ["Google_API_Key:AIzaX"])

    def test_allowlist_needs_reason_and_unexpired_date(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "allow.tsv"
            path.write_text(
                "# comment\n"
                "mobsf\tWeak hash\t2026-12-31\tOnly used for cache keys\n"
                "mobsf\tOld\t2026-12-01\tExpired yesterday\n",
                encoding="utf-8",
            )
            self.assertEqual(gate.read_allowlist(path, TODAY), {("mobsf", "Weak hash")})
            path.write_text("mobsf\tWeak hash\t2026-12-31\t \n", encoding="utf-8")
            with self.assertRaises(ValueError):
                gate.read_allowlist(path, TODAY)

    def test_main_exit_codes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            t = Path(tmp)
            (t / "score.json").write_text(json.dumps({"warning": [{"title": "Weak hash"}]}), encoding="utf-8")
            allow = t / "allow.tsv"
            allow.write_text("", encoding="utf-8")
            args = ["--mobsf", str(t / "score.json"), "--apkleaks", str(t / "none.json"),
                    "--allowlist", str(allow), "--today", "2026-12-02"]
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(gate.main(args), 1)
            allow.write_text("mobsf\tWeak hash\t2027-01-31\tReviewed\n", encoding="utf-8")
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(gate.main(args), 0)

    def test_rejects_unexpected_structure(self) -> None:
        with self.assertRaises(ValueError):
            gate.mobsf_findings([])
        with self.assertRaises(ValueError):
            gate.apkleaks_findings({"results": "x"})

    def test_finding_fails_the_process_and_fills_the_summary(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            t = Path(tmp)
            (t / "score.json").write_text(json.dumps({"high": [{"title": "Debug enabled"}]}), encoding="utf-8")
            (t / "allow.tsv").write_text("", encoding="utf-8")
            summary = t / "summary.md"
            env = {**os.environ, "GITHUB_STEP_SUMMARY": str(summary)}
            proc = subprocess.run(
                [sys.executable, "-I", str(ROOT / "tool/ci/mobile_scan_gate.py"),
                 "--mobsf", str(t / "score.json"), "--apkleaks", str(t / "none.json"),
                 "--allowlist", str(t / "allow.tsv")],
                env=env, capture_output=True, text=True, check=False,
            )
            self.assertEqual(proc.returncode, 1, proc.stdout + proc.stderr)
            self.assertIn("Debug enabled", summary.read_text(encoding="utf-8"))

    def test_workflow_step_does_not_pipe_the_gate(self) -> None:
        workflow = (ROOT / ".github/workflows/build.yml").read_text(encoding="utf-8")
        lines = [line for line in workflow.splitlines() if "mobile_scan_gate.py" in line]
        self.assertTrue(lines)
        for line in lines:
            self.assertNotIn("|", line)


if __name__ == "__main__":
    unittest.main()
