"""Tests forward_root_progress in installer/posix/engine.sh.

The engine polls the root helper's output while the helper extracts the app
and maps each helper progress line onto its own scale. The function is run in
isolation with sh, together with the engine's emit helper.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT / "installer" / "posix" / "engine.sh"
SH = shutil.which("sh")


def _function(name: str) -> str:
    text = ENGINE.read_text(encoding="utf-8")
    # One-line functions end on their own line, others at the next "}" line.
    match = re.search(rf"^{name}\(\) \{{[^\n]*\}}$", text, re.M) or re.search(
        rf"^{name}\(\) \{{.*?^\}}$", text, re.M | re.S
    )
    if match is None:
        raise AssertionError(f"{name} not found in {ENGINE}")
    return match.group(0)


@unittest.skipIf(SH is None, "needs a POSIX sh")
class ForwardRootProgressTest(unittest.TestCase):
    def run_steps(self, content: str, steps: list[str]) -> list[str]:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "root.out"
            out.write_bytes(content.encode())
            calls = "\n".join(f"forward_root_progress {s}" for s in steps)
            script = "\n".join([
                "set -u",
                _function("emit"),
                _function("forward_root_progress"),
                f"out='{out.as_posix()}'",
                "HASH_W=100; BYTES=1000; GRAND=1200; last=''; seen=0",
                calls,
            ])
            assert SH is not None
            result = subprocess.run(
                [SH, "-c", script], capture_output=True, text=True, check=True
            )
        return result.stdout.splitlines()

    def test_forwards_every_line_a_fast_helper_wrote_between_polls(self):
        helper = "".join(
            f"progress {d} 2000\n" for d in (0, 400, 800, 1200, 1600, 2000)
        ) + "log done\nresult 0 /x\n"
        lines = self.run_steps(helper, ["partial", "all"])
        # 0 maps to HASH_W, the rest in order up to HASH_W + BYTES.
        self.assertEqual(
            lines,
            [
                "progress 100 1200",
                "progress 300 1200",
                "progress 500 1200",
                "progress 700 1200",
                "progress 900 1200",
                "progress 1100 1200",
            ],
        )

    def test_no_line_twice_across_polls(self):
        helper = "progress 0 10\nprogress 5 10\nprogress 10 10\n"
        lines = self.run_steps(helper, ["partial", "partial", "all", "all"])
        self.assertEqual(
            lines,
            ["progress 100 1200", "progress 600 1200", "progress 1100 1200"],
        )

    def test_partial_skips_a_line_still_being_written(self):
        # "progress 5 1" is the start of "progress 5 10": a poll must not
        # read it as 500 %.
        lines = self.run_steps("progress 0 10\nprogress 5 1", ["partial"])
        self.assertEqual(lines, ["progress 100 1200"])

    def test_nothing_without_progress(self):
        self.assertEqual(self.run_steps("", ["partial", "all"]), [])


if __name__ == "__main__":
    unittest.main()
