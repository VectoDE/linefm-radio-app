"""Unit tests for tool/release/check_artifact_versions.py (standard library only).

Builds small stand-ins for the release files (zip/tar with version.json, a
fake executable with a version resource string) and checks that matching
versions pass and every kind of mismatch fails.

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import io
import json
import os
import tarfile
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "check_artifact_versions", ROOT / "tool/release/check_artifact_versions.py"
)
assert _spec is not None and _spec.loader is not None
cav = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cav)


def pe(product_version: str) -> bytes:
    return b"MZ..." + ("ProductVersion\0\0" + product_version + "\0").encode("utf-16-le")


def version_json(core: str, number: str) -> bytes:
    return json.dumps({"version": core, "build_number": number}).encode()


def write_release(d: str, label: str, core: str, number: str, define: str) -> None:
    p = os.path.join(d, f"linefm-radio-{label}")
    with zipfile.ZipFile(p + "-web.zip", "w") as z:
        z.writestr("version.json", version_json(core, number))
        z.writestr("main.abc.dart.js", f'x="{define}"')
    with zipfile.ZipFile(p + "-web-hosting.zip", "w") as z:
        z.writestr("nginx/linefm-app.conf", "server {}")
    with zipfile.ZipFile(p + "-windows-x64.zip", "w") as z:
        z.writestr("linefm_radio.exe", pe(f"{core}+{number}"))
        z.writestr("data/app.so", define.encode())
    with open(p + "-windows-x64-setup.exe", "wb") as f:
        f.write(pe(core + "      "))
    with tarfile.open(p + "-linux-x64.tar.gz", "w:gz") as t:
        for name, data in (
            ("./data/flutter_assets/version.json", version_json(core, number)),
            ("./lib/libapp.so", define.encode()),
        ):
            info = tarfile.TarInfo(name)
            info.size = len(data)
            t.addfile(info, io.BytesIO(data))
    with zipfile.ZipFile(p + "-android.apk", "w") as z:
        z.writestr("lib/arm64-v8a/libapp.so", define.encode())
    with zipfile.ZipFile(p + "-windows-x64.msix", "w") as z:
        z.writestr("AppxManifest.xml", f'<Package><Identity Name="x" Version="{core}.0"/></Package>')


class CheckArtifactVersionsTest(unittest.TestCase):
    def run_check(self, d, tag, apk=("1.0.0", "142")):
        def badging(apk_path):
            self.assertTrue(apk_path.endswith(".apk"))
            return apk

        return cav.run(d, tag, badging=badging)

    def test_matching_release_passes(self):
        with tempfile.TemporaryDirectory() as d:
            write_release(d, "1.0.0-rc.2", "1.0.0", "142", "1.0.0-rc.2")
            c = self.run_check(d, "v1.0.0-rc.2")
            self.assertFalse(c.failed, c.report())
            self.assertEqual(c.number, "142")
            self.assertIn("MSIX Identity Version", c.report())

    def test_wrong_app_version_define_fails(self):
        with tempfile.TemporaryDirectory() as d:
            write_release(d, "1.0.0-rc.2", "1.0.0", "142", "1.0.0-rc.1")
            c = self.run_check(d, "v1.0.0-rc.2")
            self.assertTrue(c.failed)
            self.assertIn("MISMATCH", c.report())

    def test_wrong_build_name_fails(self):
        with tempfile.TemporaryDirectory() as d:
            write_release(d, "1.0.1", "1.0.0", "142", "1.0.1")
            self.assertTrue(self.run_check(d, "v1.0.1", apk=("1.0.1", "142")).failed)

    def test_differing_build_numbers_fail(self):
        with tempfile.TemporaryDirectory() as d:
            write_release(d, "1.0.0", "1.0.0", "142", "1.0.0")
            self.assertTrue(self.run_check(d, "v1.0.0", apk=("1.0.0", "143")).failed)

    def test_missing_file_fails(self):
        with tempfile.TemporaryDirectory() as d:
            write_release(d, "1.0.0", "1.0.0", "142", "1.0.0")
            os.remove(os.path.join(d, "linefm-radio-1.0.0-android.apk"))
            c = self.run_check(d, "v1.0.0")
            self.assertTrue(c.failed)
            self.assertIn("(missing)", c.report())

    def test_pe_string(self):
        self.assertEqual(cav.pe_string(pe("0.1.0+108"), "ProductVersion"), "0.1.0+108")
        self.assertIsNone(cav.pe_string(b"nothing", "ProductVersion"))


if __name__ == "__main__":
    unittest.main()
