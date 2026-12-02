"""Coverage tests for error paths of tool/check_privacy_manifests.py."""

from __future__ import annotations

import importlib.util
import plistlib
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_privacy_manifests.py"
_spec = importlib.util.spec_from_file_location("cpm_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
cpm = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cpm)


def test_load_manifest_missing(tmp_path: Path) -> None:
    data, error = cpm.load_manifest(tmp_path / "none.plist")
    assert data is None and error is not None and "manifest is missing" in error


def test_load_manifest_invalid(tmp_path: Path) -> None:
    path = tmp_path / "bad.plist"
    path.write_bytes(b"not a plist")
    data, error = cpm.load_manifest(path)
    assert data is None and error is not None and "not a valid property list" in error


def test_load_manifest_top_level_not_a_dictionary(tmp_path: Path) -> None:
    path = tmp_path / "list.plist"
    path.write_bytes(plistlib.dumps(["a"]))
    data, error = cpm.load_manifest(path)
    assert data is None and error is not None and "not a dictionary" in error


def test_load_manifest_ok(tmp_path: Path) -> None:
    path = tmp_path / "ok.plist"
    path.write_bytes(plistlib.dumps({"a": 1}))
    assert cpm.load_manifest(path) == ({"a": 1}, None)


def test_unknown_category_is_reported() -> None:
    data = {
        "NSPrivacyAccessedAPITypes": [
            {"NSPrivacyAccessedAPIType": cpm.CATEGORY_PREFIX + "Bogus"}
        ]
    }
    assert cpm.check_declarations("m", data) == [
        f"m: unknown API category {cpm.CATEGORY_PREFIX}Bogus"
    ]


def test_block_unbalanced_and_nested() -> None:
    assert cpm._block("x { a { b } c } d", 0) == "{ a { b } c }"
    with pytest.raises(ValueError, match="unbalanced"):
        cpm._block("x { a { b }", 0)


def _pbx(buildphases: str, extra: str = "") -> str:
    return (
        "x = {\n isa = PBXNativeTarget;\n"
        f"{buildphases}\n name = Runner;\n}};\n{extra}"
    )


def test_target_not_found() -> None:
    ok, message = cpm.target_bundles_manifest("nothing", "Runner")
    assert not ok and "not found in project" in message


def test_target_without_resources_phase() -> None:
    ok, message = cpm.target_bundles_manifest(_pbx("buildPhases = ();"), "Runner")
    assert not ok and "has no Resources build phase" in message
    ok, message = cpm.target_bundles_manifest(_pbx(""), "Runner")
    assert not ok and "has no Resources build phase" in message


def test_resources_phase_not_defined() -> None:
    phases = "buildPhases = (\n AAAAAAAAAAAAAAAAAAAAAAAA /* Resources */,\n);"
    ok, message = cpm.target_bundles_manifest(_pbx(phases), "Runner")
    assert not ok and "is not defined" in message


def test_resources_phase_defined_without_manifest() -> None:
    phases = "buildPhases = (\n AAAAAAAAAAAAAAAAAAAAAAAA /* Resources */,\n);"
    phase = "AAAAAAAAAAAAAAAAAAAAAAAA /* Resources */ = {\n files = (\n );\n};\n"
    ok, message = cpm.target_bundles_manifest(_pbx(phases, phase), "Runner")
    assert not ok and "is not in Copy Bundle Resources" in message


def test_check_repository_in_empty_root(tmp_path: Path) -> None:
    problems = cpm.check_repository(tmp_path)
    assert any("manifest is missing" in p for p in problems)
    assert any("project file is missing" in p for p in problems)


def test_check_repository_ignores_missing_data_and_error(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(cpm, "load_manifest", lambda path: (None, None))
    problems = cpm.check_repository(tmp_path)
    assert not any("manifest is missing" in p for p in problems)


def test_check_repository_reports_target_problem(tmp_path: Path) -> None:
    project = tmp_path / "ios" / "Runner.xcodeproj"
    project.mkdir(parents=True)
    (project / "project.pbxproj").write_text("empty project", encoding="utf-8")
    problems = cpm.check_repository(tmp_path)
    assert any(p.startswith("ios: target Runner not found") for p in problems)


def test_main_prints_problems_and_success(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    assert cpm.main(tmp_path) == 1
    assert "privacy manifest: " in capsys.readouterr().err
    monkeypatch.setattr(cpm, "check_repository", lambda root: [])
    assert cpm.main(tmp_path) == 0
    assert "privacy manifests ok" in capsys.readouterr().out


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
