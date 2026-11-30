"""Tests for the shell helpers in tool/perf/android_frames.sh.

The SurfaceFlinger layer name comes from the device and is passed back into
the device shell: only names of the expected form are accepted and every
name is quoted for that shell.
"""

import os
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "perf" / "android_frames.sh"
BASH = shutil.which("bash")


def _functions() -> str:
    """Source text of surface_layer() and shell_quote() from the script."""
    lines = SCRIPT.read_text(encoding="utf-8").splitlines()
    out: list[str] = []
    keep = False
    for line in lines:
        if line.startswith(("surface_layer() {", "shell_quote() {")):
            keep = True
        if keep:
            out.append(line)
            if line == "}":
                keep = False
    return "\n".join(out) + "\n"


@unittest.skipIf(BASH is None, "bash not available")
class AndroidFramesShellTest(unittest.TestCase):
    def _run(self, body: str, layers: str = "") -> str:
        with tempfile.TemporaryDirectory() as tmp:
            listing = Path(tmp) / "layers.txt"
            listing.write_text(layers, encoding="utf-8")
            adb = Path(tmp) / "adb"
            adb.write_text(f"#!/usr/bin/env bash\ncat '{listing.as_posix()}'\n", encoding="utf-8")
            adb.chmod(adb.stat().st_mode | stat.S_IEXEC)
            env = dict(os.environ, PATH=f"{tmp}{os.pathsep}{os.environ.get('PATH', '')}")
            script = 'package="de.linefm.app"\nactivity=".MainActivity"\n' + _functions() + body
            result = subprocess.run(
                [str(BASH), "-c", script], capture_output=True, text=True, env=env, check=True
            )
            return result.stdout

    def test_picks_the_activity_surface(self) -> None:
        layers = (
            "Background for SurfaceView[de.linefm.app/de.linefm.app.MainActivity]\x2312\n"
            "SurfaceView[de.linefm.app/de.linefm.app.MainActivity]\x2311\n"
            "SurfaceView[de.linefm.app/de.linefm.app.MainActivity](BLAST)\x2313\n"
        )
        out = self._run("surface_layer\n", layers)
        self.assertEqual(out.strip(), "SurfaceView[de.linefm.app/de.linefm.app.MainActivity](BLAST)\x2313")

    def test_rejects_unexpected_names(self) -> None:
        layers = (
            "SurfaceView[de.linefm.app/de.linefm.app.MainActivity]'; reboot; '\x231\n"
            "SurfaceView[deXlinefmXapp/deXlinefmXappXMainActivity]\x232\n"
            "SurfaceView[com.other/com.other.MainActivity]\x233\n"
        )
        self.assertEqual(self._run("surface_layer\n", layers).strip(), "")

    def test_shell_quote_survives_single_quotes(self) -> None:
        out = self._run("""q="$(shell_quote "a'b; rm x")"\neval "v=$q"\nprintf '%s' "$v"\n""")
        self.assertEqual(out, "a'b; rm x")


if __name__ == "__main__":
    unittest.main()
