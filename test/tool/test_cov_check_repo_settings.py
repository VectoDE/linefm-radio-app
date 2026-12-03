"""Coverage tests for the entry points of tool/check_repo_settings.py."""

from __future__ import annotations

import importlib.util
import json
import runpy
import subprocess
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_repo_settings.py"
_spec = importlib.util.spec_from_file_location("crs_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
crs = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(crs)


def test_validate_rejects_non_object() -> None:
    assert crs.validate_target([1]) == ["target file: must be a JSON object"]


def test_gh_json_parses_stdout(monkeypatch: pytest.MonkeyPatch) -> None:
    seen: dict[str, Any] = {}

    def fake_run(cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[str]:
        seen["cmd"] = cmd
        seen["kwargs"] = _kwargs
        return subprocess.CompletedProcess(cmd, 0, stdout='{"a": 1}', stderr="")

    monkeypatch.setattr(crs.subprocess, "run", fake_run)
    assert crs.gh_json(["api", "x"]) == {"a": 1}
    assert seen["cmd"] == ["gh", "api", "x"]
    assert seen["kwargs"]["check"] is True


def _write(tmp_path: Path, data: Any) -> Path:
    path = tmp_path / "t.json"
    path.write_text(json.dumps(data), encoding="utf-8")
    return path


def test_main_unreadable_target(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert crs.main(["--target", str(tmp_path / "missing.json")]) == 1
    assert "missing.json" in capsys.readouterr().err


def test_main_invalid_json(tmp_path: Path) -> None:
    bad = tmp_path / "bad.json"
    bad.write_text("{", encoding="utf-8")
    assert crs.main(["--target", str(bad)]) == 1


def test_main_validate_ok(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert crs.main(["--validate", "--target", str(_write(tmp_path, {"topics": ["a"]}))]) == 0
    assert "Target file is valid." in capsys.readouterr().out


def test_main_validate_findings(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert crs.main(["--validate", "--target", str(_write(tmp_path, {"nope": 1}))]) == 1
    captured = capsys.readouterr()
    assert "unknown key 'nope'" in captured.out
    assert "1 difference(s)" in captured.err


def test_main_live_requires_repo(tmp_path: Path) -> None:
    with pytest.raises(SystemExit) as exc:
        crs.main(["--target", str(_write(tmp_path, {}))])
    assert exc.value.code == 2


def test_main_live_match_and_difference(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    target = _write(tmp_path, {"description": "d"})
    monkeypatch.setattr(crs, "fetch_live", lambda _repo: {"description": "d"})
    assert crs.main(["--repo", "o/n", "--target", str(target)]) == 0
    assert "match the target state" in capsys.readouterr().out
    monkeypatch.setattr(crs, "fetch_live", lambda _repo: {"description": "x"})
    assert crs.main(["--repo", "o/n", "--target", str(target)]) == 1


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    target = _write(tmp_path, {})
    monkeypatch.setattr("sys.argv", ["x", "--validate", "--target", str(target)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
