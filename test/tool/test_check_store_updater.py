"""Unit tests for tool/check_store_updater.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("csu", ROOT / "tool/check_store_updater.py")
assert _spec is not None and _spec.loader is not None
csu = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(csu)


def tmpdir() -> Path:
    return Path(tempfile.mkdtemp())


def run_main(args: list[str]) -> tuple[int, str]:
    """Run main() with stdout and stderr captured so no annotation reaches the CI log."""
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = csu.main(args)
    return code, out.getvalue() + err.getvalue()


class ScanTest(unittest.TestCase):
    def test_clean_zip(self) -> None:
        p = tmpdir() / "a.aab"
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as zf:
            zf.writestr("base/lib/arm64-v8a/libapp.so", b"nothing to see")
        self.assertEqual(csu.scan_path(p), [])

    def test_marker_inside_compressed_zip(self) -> None:
        p = tmpdir() / "a.msix"
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as zf:
            zf.writestr("app/data/app.so", b"xx package:linefm/core/update/update_service.dart xx")
        errors = csu.scan_path(p)
        self.assertEqual(len(errors), 1)
        self.assertIn("update_service", errors[0])

    def test_directory_scan_finds_sparkle(self) -> None:
        d = tmpdir()
        (d / "Frameworks").mkdir()
        (d / "Frameworks" / "bin").write_bytes(b"..Sparkle.framework..")
        self.assertEqual(len(csu.scan_path(d)), 1)

    def test_main_exit_codes(self) -> None:
        d = tmpdir()
        clean = d / "clean.bin"
        clean.write_bytes(b"ok")
        dirty = d / "dirty.bin"
        dirty.write_bytes(b"UPDATER_ED25519")
        code, output = run_main([str(clean)])
        self.assertEqual(code, 0)
        self.assertNotIn("error", output)
        code, output = run_main([str(dirty)])
        self.assertEqual(code, 1)
        self.assertIn("contains updater marker 'UPDATER_ED25519'", output)
        code, output = run_main([str(d / "missing")])
        self.assertEqual(code, 1)
        self.assertIn("not found", output)


class ConfigTest(unittest.TestCase):
    def repo(self, workflow_line: str, example: str = "enabled: false\n") -> Path:
        r = tmpdir()
        (r / ".github/workflows").mkdir(parents=True)
        (r / "config").mkdir()
        (r / "config/updater.example.yaml").write_text(example, encoding="utf-8")
        for rel in csu.BUILDING_STORE_WORKFLOWS:
            (r / rel).parent.mkdir(parents=True, exist_ok=True)
            (r / rel).write_text(f"run: {workflow_line}\n", encoding="utf-8")
        return r

    def test_repo_passes(self) -> None:
        self.assertEqual(csu.check_config(ROOT), [])

    def test_explicit_off_switch_passes(self) -> None:
        r = self.repo("flutter build windows --release " + csu.OFF_SWITCH)
        self.assertEqual(csu.check_config(r), [])

    def test_missing_off_switch_fails(self) -> None:
        r = self.repo("flutter build windows --release")
        self.assertEqual(len(csu.check_config(r)), len(csu.BUILD_SWITCH_RULES) - 1)

    def test_enabled_in_store_workflow_fails(self) -> None:
        r = self.repo("flutter build ios --dart-define=UPDATER_ENABLED=true " + csu.OFF_SWITCH)
        errors = csu.check_config(r)
        self.assertEqual(len(errors), 3)
        self.assertTrue(all("enables UPDATER_ENABLED" in e for e in errors))

    def test_direct_download_targets_may_omit_the_switch(self) -> None:
        r = self.repo("flutter build windows " + csu.OFF_SWITCH)
        (r / ".github/workflows/build.yml").write_text("run: flutter build macos --release\n", encoding="utf-8")
        self.assertEqual(csu.check_config(r), [])

    def test_android_and_web_builds_need_the_switch(self) -> None:
        r = self.repo("flutter build windows " + csu.OFF_SWITCH)
        for target in ("apk", "appbundle", "web", "ios"):
            (r / ".github/workflows/build.yml").write_text(f"run: flutter build {target} --release\n", encoding="utf-8")
            self.assertEqual(len(csu.check_config(r)), 1, target)

    def test_example_enabled_fails(self) -> None:
        r = self.repo("echo hi", example="enabled: true\n")
        self.assertEqual(len(csu.check_config(r)), 1)

    def test_continuation_lines_are_joined(self) -> None:
        r = self.repo("flutter build ios \\\n  " + csu.OFF_SWITCH)
        self.assertEqual(csu.check_config(r), [])


if __name__ == "__main__":
    unittest.main()
