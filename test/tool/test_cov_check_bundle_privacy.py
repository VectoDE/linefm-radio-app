"""Coverage tests for tool/check_bundle_privacy.py (resource bundles, helpers, CLI)."""

from __future__ import annotations

import importlib.util
import json
import plistlib
import runpy
import subprocess
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_bundle_privacy.py"
_spec = importlib.util.spec_from_file_location("cbp_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
cbp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cbp)


def _manifest(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(plistlib.dumps({"NSPrivacyTracking": False}))


def _ios_app(tmp_path: Path) -> Path:
    app = tmp_path / "Runner.app"
    app.mkdir()
    (app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleExecutable": "Runner"}))
    _manifest(app / cbp.MANIFEST)
    return app


def test_otool_linker_parses_library_names(monkeypatch: pytest.MonkeyPatch) -> None:
    out = "bin:\n\t/usr/lib/libSystem.B.dylib (compatibility)\n\t/x/CoreBluetooth (c)\n"

    def fake(cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[str]:
        assert cmd[:2] == ["otool", "-L"]
        return subprocess.CompletedProcess(cmd, 0, stdout=out, stderr="")

    monkeypatch.setattr(cbp.subprocess, "run", fake)
    assert cbp.otool_linker(Path("bin")) == ["/usr/lib/libSystem.B.dylib", "/x/CoreBluetooth"]


def test_read_info_with_broken_plist(tmp_path: Path) -> None:
    (tmp_path / "Info.plist").write_bytes(b"not a plist")
    assert cbp.read_info(tmp_path) == {}


def test_parse_manifest_root_not_a_dictionary(tmp_path: Path) -> None:
    path = tmp_path / "m.plist"
    path.write_bytes(plistlib.dumps(["a"]))
    assert cbp.parse_manifest(path) == {"path": str(path), "error": "root is not a dictionary"}


def test_parse_manifest_invalid(tmp_path: Path) -> None:
    path = tmp_path / "m.plist"
    path.write_bytes(b"junk")
    assert "error" in cbp.parse_manifest(path)


def test_resource_bundles_claimed_and_unclaimed(tmp_path: Path) -> None:
    app = _ios_app(tmp_path)
    (app / "Frameworks" / "Foo.framework").mkdir(parents=True)
    _manifest(app / "Foo_Resources.bundle" / cbp.MANIFEST)
    _manifest(app / "Other.bundle" / cbp.MANIFEST)
    (app / "Empty.bundle").mkdir()
    report = cbp.build_report(app, None)
    by_name = {b["name"]: b for b in report["bundles"]}
    assert len(by_name["Foo"]["manifests"]) == 1
    assert by_name["Other"]["kind"] == "resource bundle"
    assert "Foo_Resources" not in by_name
    assert "Empty" not in by_name


def test_build_report_with_linker_and_signer(tmp_path: Path) -> None:
    app = _ios_app(tmp_path)
    (app / "Runner").write_bytes(b"")
    (app / "Frameworks" / "Foo.framework").mkdir(parents=True)
    signed: list[Path] = []

    def signer(path: Path) -> dict[str, Any]:
        signed.append(path)
        return {"state": "invalid", "signer": [], "team": None, "detail": "bad seal"}

    report = cbp.build_report(app, lambda _exe: ["CoreBluetooth.framework"], signer)
    assert report["bluetooth"]["linked_by"] == ["Runner"]
    assert [p.name for p in signed] == ["Foo.framework"]
    problems = cbp.findings(report)
    assert any("code signature does not verify: bad seal" in p for p in problems)
    assert any("CoreBluetooth linked by Runner" in p for p in problems)


def test_main_bundle_not_found(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert cbp.main([str(tmp_path / "none.app"), "--out", str(tmp_path / "o")]) == 1
    assert "bundle not found" in capsys.readouterr().err


def test_main_writes_reports(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    app = _ios_app(tmp_path)
    monkeypatch.setattr(cbp.shutil, "which", lambda _name: None)
    out = tmp_path / "out"
    assert cbp.main([str(app), "--out", str(out)]) == 0
    data = json.loads((out / "privacy-report-runner.json").read_text(encoding="utf-8"))
    assert data["findings"] == []
    assert "Result: ok" in (out / "privacy-report-runner.md").read_text(encoding="utf-8")
    assert "Privacy report" in capsys.readouterr().out


def test_main_uses_tools_and_fails_on_findings(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    app = tmp_path / "Bare.app"
    app.mkdir()
    monkeypatch.setattr(cbp.shutil, "which", lambda name: f"/bin/{name}")
    monkeypatch.setattr(cbp, "otool_linker", lambda _exe: [])
    monkeypatch.setattr(cbp, "codesign_signer", lambda _path: {"state": "valid"})
    assert cbp.main([str(app), "--out", str(tmp_path / "out")]) == 1


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x", str(tmp_path / "none.app"), "--out", str(tmp_path)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 1
