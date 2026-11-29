"""Unit tests for tool/check_privacy_manifests.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    "check_privacy_manifests", ROOT / "tool/check_privacy_manifests.py"
)
assert _spec is not None and _spec.loader is not None
cpm = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cpm)

MANIFEST_TEMPLATE = """<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>NSPrivacyAccessedAPITypes</key><array>%s</array>
</dict></plist>
"""

ENTRY = """<dict><key>NSPrivacyAccessedAPIType</key>
<string>NSPrivacyAccessedAPICategory%s</string>
<key>NSPrivacyAccessedAPITypeReasons</key><array>%s</array></dict>"""

PBX_TEMPLATE = """
		AAAAAAAAAAAAAAAAAAAAAAAA /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			files = (
%s			);
		};
		BBBBBBBBBBBBBBBBBBBBBBBB /* Other */ = {
			isa = PBXSourcesBuildPhase;
			files = (
			);
		};
		CCCCCCCCCCCCCCCCCCCCCCCC = {
			isa = PBXNativeTarget;
			buildPhases = (
				BBBBBBBBBBBBBBBBBBBBBBBB /* Other */,
				AAAAAAAAAAAAAAAAAAAAAAAA /* Resources */,
			);
			name = Runner;
		};
"""

BUNDLED = "\t\t\t\tDDDDDDDDDDDDDDDDDDDDDDDD /* PrivacyInfo.xcprivacy in Resources */,\n"


def manifest(*entries: str) -> str:
    return MANIFEST_TEMPLATE % "".join(entries)


def entry(category: str, *codes: str) -> str:
    return ENTRY % (category, "".join(f"<string>{c}</string>" for c in codes))


class DeclarationTest(unittest.TestCase):
    def test_documented_reason_passes(self) -> None:
        data = {"NSPrivacyAccessedAPITypes": [{
            "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
            "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
        }]}
        self.assertEqual(cpm.check_declarations("m", data), [])

    def test_unknown_reason_fails(self) -> None:
        data = {"NSPrivacyAccessedAPITypes": [{
            "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
            "NSPrivacyAccessedAPITypeReasons": ["ZZZZ.9"],
        }]}
        self.assertEqual(len(cpm.check_declarations("m", data)), 1)

    def test_reason_of_other_category_fails(self) -> None:
        data = {"NSPrivacyAccessedAPITypes": [{
            "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryDiskSpace",
            "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
        }]}
        self.assertEqual(len(cpm.check_declarations("m", data)), 1)

    def test_empty_reasons_fail(self) -> None:
        data = {"NSPrivacyAccessedAPITypes": [{
            "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryFileTimestamp",
            "NSPrivacyAccessedAPITypeReasons": [],
        }]}
        self.assertEqual(len(cpm.check_declarations("m", data)), 1)


class BundleTest(unittest.TestCase):
    def test_manifest_in_resources(self) -> None:
        ok, _ = cpm.target_bundles_manifest(PBX_TEMPLATE % BUNDLED, "Runner")
        self.assertTrue(ok)

    def test_manifest_missing_from_resources(self) -> None:
        ok, message = cpm.target_bundles_manifest(PBX_TEMPLATE % "", "Runner")
        self.assertFalse(ok)
        self.assertIn("Copy Bundle Resources", message)

    def test_unknown_target(self) -> None:
        ok, _ = cpm.target_bundles_manifest(PBX_TEMPLATE % BUNDLED, "Nope")
        self.assertFalse(ok)


class RepositoryFixtureTest(unittest.TestCase):
    def build(self, root: Path, *, manifest_text: str | None, swift: str, pbx: str) -> None:
        for project, target, source in cpm.TARGETS:
            directory = root / source
            directory.mkdir(parents=True, exist_ok=True)
            (directory / "Code.swift").write_text(swift, encoding="utf-8")
            if manifest_text is not None:
                (directory / cpm.MANIFEST).write_text(manifest_text, encoding="utf-8")
            project_dir = root / project / "Runner.xcodeproj"
            project_dir.mkdir(parents=True, exist_ok=True)
            text = pbx.replace("name = Runner;", f"name = {target};")
            # Both iOS targets live in one project file.
            existing = project_dir / "project.pbxproj"
            existing.write_text(
                (existing.read_text(encoding="utf-8") if existing.exists() else "") + text,
                encoding="utf-8",
            )

    def run_check(self, **kwargs) -> list[str]:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.build(root, **kwargs)
            return cpm.check_repository(root)

    def test_clean_fixture(self) -> None:
        problems = self.run_check(
            manifest_text=manifest(entry("UserDefaults", "CA92.1")),
            swift="let d = UserDefaults.standard",
            pbx=PBX_TEMPLATE % BUNDLED,
        )
        self.assertEqual(problems, [])

    def test_missing_manifest(self) -> None:
        problems = self.run_check(manifest_text=None, swift="", pbx=PBX_TEMPLATE % BUNDLED)
        self.assertTrue(any("manifest is missing" in p for p in problems))

    def test_undeclared_api_use(self) -> None:
        problems = self.run_check(
            manifest_text=manifest(),
            swift="let t = ProcessInfo.processInfo.systemUptime",
            pbx=PBX_TEMPLATE % BUNDLED,
        )
        self.assertTrue(any("SystemBootTime" in p for p in problems))

    def test_manifest_not_bundled(self) -> None:
        problems = self.run_check(
            manifest_text=manifest(), swift="", pbx=PBX_TEMPLATE % ""
        )
        self.assertTrue(any("Copy Bundle Resources" in p for p in problems))


class RepositoryTest(unittest.TestCase):
    def test_repository_is_clean(self) -> None:
        self.assertEqual(cpm.check_repository(ROOT), [])


if __name__ == "__main__":
    unittest.main()
