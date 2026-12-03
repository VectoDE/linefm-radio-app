"""Unit tests for tool/check_screenshot_mode.py (standard library only).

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
_spec = importlib.util.spec_from_file_location("csm", ROOT / "tool/check_screenshot_mode.py")
assert _spec is not None and _spec.loader is not None
csm = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(csm)


def tmpdir() -> Path:
    return Path(tempfile.mkdtemp())


def run_main(args: list[str]) -> tuple[int, str]:
    """Run main() with stdout and stderr captured so no annotation reaches the CI log."""
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = csm.main(args)
    return code, out.getvalue() + err.getvalue()


class ScanTest(unittest.TestCase):
    def test_clean_zip(self) -> None:
        p = tmpdir() / "a.aab"
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as zf:
            zf.writestr("base/lib/arm64-v8a/libapp.so", b"Demo nothing to see")
        self.assertEqual(csm.scan_path(p), [])

    def test_demo_artist_inside_compressed_zip(self) -> None:
        p = tmpdir() / "a.apk"
        with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as zf:
            zf.writestr("lib/arm64-v8a/libapp.so", b"xx Demo-Interpret xx")
        errors = csm.scan_path(p)
        self.assertEqual(len(errors), 1)
        self.assertIn("Demo-Interpret", errors[0])

    def test_utf16_application_id_in_binary_xml(self) -> None:
        d = tmpdir()
        (d / "AndroidManifest.xml").write_bytes("de.linefm.app.screenshots".encode("utf-16-le"))
        errors = csm.scan_path(d)
        self.assertEqual(len(errors), 1)
        self.assertIn("de.linefm.app.screenshots", errors[0])

    def test_regular_application_id_passes(self) -> None:
        d = tmpdir()
        (d / "AndroidManifest.xml").write_bytes("de.linefm.app".encode("utf-16-le"))
        self.assertEqual(csm.scan_path(d), [])

    def test_main_exit_codes(self) -> None:
        d = tmpdir()
        clean = d / "clean.bin"
        clean.write_bytes(b"ok")
        dirty = d / "dirty.bin"
        dirty.write_bytes(b"Demo Track ")
        code, output = run_main([str(clean)])
        self.assertEqual(code, 0)
        self.assertNotIn("error", output)
        code, output = run_main([str(dirty)])
        self.assertEqual(code, 1)
        self.assertIn("contains screenshot mode marker 'Demo Track'", output)
        code, output = run_main([str(d / "missing")])
        self.assertEqual(code, 1)
        self.assertIn("not found", output)
        code, _ = run_main([])
        self.assertEqual(code, 2)


class ConfigTest(unittest.TestCase):
    def repo(self, workflow_line: str) -> Path:
        r = tmpdir()
        (r / ".github/workflows").mkdir(parents=True)
        (r / ".github/workflows/build.yml").write_text(f"run: {workflow_line}\n", encoding="utf-8")
        return r

    def test_repo_passes(self) -> None:
        self.assertEqual(csm.check_config(ROOT), [])

    def test_plain_build_passes(self) -> None:
        self.assertEqual(csm.check_config(self.repo("flutter build appbundle --release")), [])

    def test_enabled_in_workflow_fails(self) -> None:
        r = self.repo("flutter build apk --dart-define=SCREENSHOT_MODE=true")
        self.assertEqual(len(csm.check_config(r)), 1)

    def test_enabled_in_config_json_fails(self) -> None:
        r = self.repo("echo hi")
        (r / "config").mkdir()
        (r / "config/app.json").write_text('{"SCREENSHOT_MODE": "true"}', encoding="utf-8")
        self.assertEqual(len(csm.check_config(r)), 1)


class CaptureWorkflowTest(unittest.TestCase):
    """screenshots.yml is the only workflow that may enable the mode."""

    GOOD = (
        "run: flutter build apk --profile --dart-define=SCREENSHOT_MODE=true\n"
        "  - uses: actions/upload-artifact@abc # v7\n    with:\n      name: shots-android\n      path: x\n"
    )

    def repo(self, name: str, body: str) -> Path:
        r = tmpdir()
        (r / ".github/workflows").mkdir(parents=True)
        (r / ".github/workflows" / name).write_text(body, encoding="utf-8")
        return r

    def test_capture_workflow_may_enable_the_mode(self) -> None:
        self.assertEqual(csm.check_config(self.repo("screenshots.yml", self.GOOD)), [])

    def test_other_workflow_still_forbidden(self) -> None:
        self.assertEqual(len(csm.check_config(self.repo("pages.yml", self.GOOD))), 1)

    def test_secrets_forbidden(self) -> None:
        r = self.repo("screenshots.yml", self.GOOD + "env: ${{ secrets.TOKEN }}\n")
        self.assertTrue(any("secrets" in e for e in csm.check_config(r)))

    def test_signing_forbidden(self) -> None:
        r = self.repo("screenshots.yml", self.GOOD + "run: echo keystore\n")
        self.assertTrue(any("signing" in e for e in csm.check_config(r)))

    def test_release_and_store_output_forbidden(self) -> None:
        for line in ("flutter build appbundle", "gh release upload v1 x", "flutter build apk --release", "fastlane supply"):
            r = self.repo("screenshots.yml", self.GOOD + f"run: {line}\n")
            self.assertTrue(any("release or store" in e for e in csm.check_config(r)), line)

    def test_only_capture_artifacts_may_be_uploaded(self) -> None:
        extra = "  - uses: actions/upload-artifact@abc\n    with:\n      name: app-build\n      path: build\n"
        r = self.repo("screenshots.yml", self.GOOD + extra)
        self.assertTrue(any("not a capture" in e for e in csm.check_config(r)))

    def test_real_workflow_obeys_the_rules(self) -> None:
        text = (ROOT / ".github/workflows/screenshots.yml").read_text(encoding="utf-8")
        self.assertEqual(csm.check_capture_workflow(text), [])


if __name__ == "__main__":
    unittest.main()
