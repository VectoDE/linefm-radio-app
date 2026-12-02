"""Coverage tests for tool/release/check_artifact_versions.py error paths and entry point."""

from __future__ import annotations

import importlib.util
import runpy
import subprocess
import tarfile
import zipfile
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "release" / "check_artifact_versions.py"
_spec = importlib.util.spec_from_file_location("cav_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
cav = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cav)


def _completed(out: str) -> Any:
    def run(cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[str]:
        return subprocess.CompletedProcess(cmd, 0, stdout=out, stderr="")

    return run


def test_aapt2_from_path_parses_badging(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(cav.shutil, "which", lambda _name: "/bin/aapt2")
    monkeypatch.setattr(
        cav.subprocess, "run", _completed("package: versionCode='7' versionName='1.2.3'")
    )
    assert cav.aapt2_badging("a.apk") == ("1.2.3", "7")


def test_aapt2_without_version_in_output(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(cav.shutil, "which", lambda _name: "/bin/aapt2")
    monkeypatch.setattr(cav.subprocess, "run", _completed("nothing"))
    with pytest.raises(RuntimeError, match="no version"):
        cav.aapt2_badging("a.apk")


def test_aapt2_found_in_build_tools(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    for version in ("33.0.0", "34.0.0"):
        tool = tmp_path / "build-tools" / version / "aapt2.exe"
        tool.parent.mkdir(parents=True)
        tool.write_text("", encoding="utf-8")
    monkeypatch.setattr(cav.shutil, "which", lambda _name: None)
    monkeypatch.setenv("ANDROID_HOME", str(tmp_path))
    used: list[str] = []

    def run(cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[str]:
        used.append(cmd[0])
        return subprocess.CompletedProcess(
            cmd, 0, stdout="versionCode='1' versionName='0.1.0'", stderr=""
        )

    monkeypatch.setattr(cav.subprocess, "run", run)
    assert cav.aapt2_badging("a.apk") == ("0.1.0", "1")
    assert "34.0.0" in used[0]


def test_aapt2_missing(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(cav.shutil, "which", lambda _name: None)
    monkeypatch.delenv("ANDROID_HOME", raising=False)
    monkeypatch.delenv("ANDROID_SDK_ROOT", raising=False)
    with pytest.raises(RuntimeError, match="aapt2 not found"):
        cav.aapt2_badging("a.apk")


def test_web_zip_without_version_json(tmp_path: Path) -> None:
    path = tmp_path / "w-web.zip"
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("index.html", "x")
    checker = cav.Checker("1.0.0")
    checker.web(str(path))
    assert checker.failed
    assert checker.rows[0][1:4] == ("version.json", "(missing)", "present")


def test_tar_read_rejects_directories(tmp_path: Path) -> None:
    path = tmp_path / "a.tar"
    info = tarfile.TarInfo("dir")
    info.type = tarfile.DIRTYPE
    with tarfile.open(path, "w") as t:
        t.addfile(info)
    with tarfile.open(path) as t, pytest.raises(KeyError, match="not a regular file"):
        cav._tar_read(t, t.getmember("dir"))


def test_one_missing_suffix() -> None:
    assert cav._one(["a/b.exe", "b.exe"], "b.exe") == "b.exe"
    with pytest.raises(KeyError, match="missing"):
        cav._one(["x"], "b.exe")


def test_run_records_unreadable_artifact(tmp_path: Path) -> None:
    (tmp_path / "linefm-radio-1.0.0-web.zip").write_bytes(b"not a zip")
    checker = cav.run(str(tmp_path), "v1.0.0")
    rows = [r for r in checker.rows if r[1] == "readable"]
    assert rows and rows[0][0] == "linefm-radio-1.0.0-web.zip"
    assert checker.failed


def test_run_processes_msix_files(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    (tmp_path / "x.msix").write_bytes(b"")
    seen: list[str] = []
    monkeypatch.setattr(cav.Checker, "msix", lambda _self, path: seen.append(path))
    cav.run(str(tmp_path), "1.0.0")
    assert seen == [str(tmp_path / "x.msix")]


def test_main_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert cav.main(["x"]) == 2
    assert capsys.readouterr().out.strip()


def test_main_reports_and_returns_status(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(cav, "REQUIRED", [])
    assert cav.main(["x", str(tmp_path), "1.0.0"]) == 0
    assert "File | Check" in capsys.readouterr().out
    monkeypatch.setattr(cav, "REQUIRED", ["-web.zip"])
    assert cav.main(["x", str(tmp_path), "1.0.0"]) == 1


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 2
