"""Unit tests for tool/check_bundle_privacy.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import plistlib
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "check_bundle_privacy", ROOT / "tool/check_bundle_privacy.py"
)
assert _spec is not None and _spec.loader is not None
cbp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cbp)


def manifest(path: Path, apis=("UserDefaults",), tracking=False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = {
        "NSPrivacyTracking": tracking,
        "NSPrivacyAccessedAPITypes": [
            {"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategory" + a,
             "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]} for a in apis
        ],
    }
    path.write_bytes(plistlib.dumps(data))


def info(path: Path, **values) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(plistlib.dumps({"CFBundleExecutable": "Runner", **values}))


class IosBundleTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.app = Path(self._tmp.name) / "Runner.app"
        info(self.app / "Info.plist")
        (self.app / "Runner").write_bytes(b"")
        manifest(self.app / cbp.MANIFEST)
        appex = self.app / "PlugIns" / "Widget.appex"
        info(appex / "Info.plist", CFBundleExecutable="Widget")
        manifest(appex / cbp.MANIFEST, apis=())

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def report(self, linker=None):
        r = cbp.build_report(self.app, linker)
        return r, cbp.findings(r)

    def test_complete_bundle_passes(self) -> None:
        manifest(self.app / "Frameworks" / "Flutter.framework" / cbp.MANIFEST)
        r, problems = self.report()
        self.assertEqual(problems, [])
        kinds = {b["name"]: b["kind"] for b in r["bundles"]}
        self.assertEqual(kinds, {"Runner": "app", "Widget": "extension", "Flutter": "framework"})

    def test_listed_sdk_without_manifest_fails(self) -> None:
        (self.app / "Frameworks" / "Protobuf.framework").mkdir(parents=True)
        _, problems = self.report()
        self.assertEqual(len(problems), 1)
        self.assertIn("Protobuf", problems[0])

    def test_unlisted_framework_without_manifest_is_reported_only(self) -> None:
        (self.app / "Frameworks" / "GoogleCast.framework").mkdir(parents=True)
        r, problems = self.report()
        self.assertEqual(problems, [])
        self.assertIn("| GoogleCast | framework | no | none |", cbp.markdown(r, problems))
        self.assertIn("| - | - | not checked |", cbp.markdown(r, problems))

    def test_spm_resource_bundle_counts_for_its_framework(self) -> None:
        (self.app / "Frameworks" / "Protobuf.framework").mkdir(parents=True)
        manifest(self.app / "Protobuf_Protobuf.bundle" / cbp.MANIFEST)
        _, problems = self.report()
        self.assertEqual(problems, [])

    def test_extension_without_manifest_fails(self) -> None:
        (self.app / "PlugIns" / "Widget.appex" / cbp.MANIFEST).unlink()
        _, problems = self.report()
        self.assertEqual(problems, ["Widget (extension): no PrivacyInfo.xcprivacy"])

    def test_malformed_manifest_fails(self) -> None:
        (self.app / cbp.MANIFEST).write_text("not a plist", encoding="utf-8")
        _, problems = self.report()
        self.assertTrue(problems[0].startswith("Runner: malformed manifest"))

    def test_corebluetooth_needs_usage_description(self) -> None:
        def linker(binary: Path) -> list[str]:
            return ["/System/Library/Frameworks/CoreBluetooth.framework/CoreBluetooth"] \
                if binary.name == "Runner" else []

        r, problems = self.report(linker)
        self.assertEqual(r["bluetooth"]["linked_by"], ["Runner"])
        self.assertIn("NSBluetoothAlwaysUsageDescription", problems[0])
        info(self.app / "Info.plist", NSBluetoothAlwaysUsageDescription="Cast")
        _, problems = self.report(linker)
        self.assertEqual(problems, [])

    def test_main_writes_reports(self) -> None:
        out = Path(self._tmp.name) / "out"
        self.assertEqual(cbp.main([str(self.app), "--out", str(out)]), 0)
        self.assertTrue((out / "privacy-report-runner.md").is_file())
        self.assertTrue((out / "privacy-report-runner.json").is_file())


def completed(returncode: int = 0, stdout: str = "", stderr: str = ""):
    return subprocess.CompletedProcess([], returncode, stdout, stderr)


SIGNED = """Executable=/x/GoogleCast.framework/GoogleCast
Identifier=com.google.GoogleCast
Authority=Apple Distribution: Google LLC (EQHXZ8M8AV)
Authority=Apple Worldwide Developer Relations Certification Authority
Authority=Apple Root CA
TeamIdentifier=EQHXZ8M8AV
"""

UNSIGNED = {"state": "unsigned", "signer": [], "team": None, "detail": ""}


def bundle_with(tmp: str, framework: str) -> tuple[Path, Path]:
    app = Path(tmp) / "Runner.app"
    info(app / "Info.plist")
    manifest(app / cbp.MANIFEST)
    fw = app / "Frameworks" / f"{framework}.framework"
    fw.mkdir(parents=True)
    return app, fw


class SignatureTest(unittest.TestCase):
    def run_signer(self, *calls):
        with mock.patch.object(cbp.subprocess, "run", side_effect=list(calls)) as run:
            sig = cbp.codesign_signer(Path("GoogleCast.framework"))
        return sig, run

    def test_valid_signature_reports_signer(self) -> None:
        sig, run = self.run_signer(completed(stderr=SIGNED), completed())
        self.assertEqual(sig["state"], "valid")
        self.assertEqual(sig["team"], "EQHXZ8M8AV")
        self.assertEqual(
            cbp.signer_text(sig),
            "valid: Apple Distribution: Google LLC (EQHXZ8M8AV) (EQHXZ8M8AV)")
        verify_args = run.call_args_list[1].args[0]
        self.assertEqual(verify_args[:4], ["codesign", "--verify", "--strict", "--verbose=2"])

    def test_unsigned_is_not_verified(self) -> None:
        sig, run = self.run_signer(
            completed(1, stderr="x: code object is not signed at all"))
        self.assertEqual(sig["state"], "unsigned")
        self.assertEqual(run.call_count, 1)
        self.assertEqual(cbp.signer_text(sig), "unsigned")

    def test_linker_signed_counts_as_unsigned(self) -> None:
        shown = ("Executable=/x/Sentry.framework/Sentry\n"
                 "CodeDirectory v=20400 size=1 flags=0x20002(adhoc,linker-signed) hashes=1\n"
                 "Signature=adhoc\n")
        sig, run = self.run_signer(completed(stderr=shown))
        self.assertEqual(sig["state"], "unsigned")
        self.assertEqual(run.call_count, 1)

    def test_adhoc_signature(self) -> None:
        sig, _ = self.run_signer(
            completed(stderr="Signature=adhoc\nTeamIdentifier=not set\n"), completed())
        self.assertEqual(cbp.signer_text(sig), "valid: ad-hoc")

    def test_invalid_signature_fails(self) -> None:
        sig, _ = self.run_signer(
            completed(stderr=SIGNED),
            completed(1, stderr="a sealed resource is missing or invalid"))
        self.assertEqual(sig["state"], "invalid")
        with tempfile.TemporaryDirectory() as tmp:
            app, fw = bundle_with(tmp, "GoogleCast")
            r = cbp.build_report(app, None, lambda p: sig if p == fw else UNSIGNED)
            problems = cbp.findings(r)
            self.assertEqual(problems, [
                "GoogleCast: code signature does not verify: "
                "a sealed resource is missing or invalid"])
            self.assertIn("| invalid: Apple Distribution: Google LLC",
                          cbp.markdown(r, problems))

    def test_unsigned_framework_is_reported_only(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            app, _ = bundle_with(tmp, "App")
            r = cbp.build_report(app, None, lambda _p: UNSIGNED)
            self.assertEqual(cbp.findings(r), [])
            self.assertIn("| unsigned |", cbp.markdown(r, []))


class MacosBundleTest(unittest.TestCase):
    def test_manifest_in_contents_resources(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            app = Path(tmp) / "LINEFM.app"
            info(app / "Contents" / "Info.plist")
            manifest(app / "Contents" / "Resources" / cbp.MANIFEST)
            fw = app / "Contents" / "Frameworks" / "FlutterMacOS.framework"
            manifest(fw / "Versions" / "A" / "Resources" / cbp.MANIFEST)
            r = cbp.build_report(app, None)
            self.assertEqual(cbp.findings(r), [])
            self.assertEqual(len(r["bundles"]), 2)
            self.assertIn("not checked", cbp.markdown(r, []))


if __name__ == "__main__":
    unittest.main()
