"""Coverage tests for tool/perf/bundle_budget.py."""

from __future__ import annotations

import importlib.util
import json
import runpy
import sys
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "perf" / "bundle_budget.py"
_spec = importlib.util.spec_from_file_location("bb_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
bb = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = bb
_spec.loader.exec_module(bb)


def _web(tmp_path: Path) -> Path:
    web = tmp_path / "web"
    web.mkdir()
    (web / "main.js").write_bytes(b"a" * 1000)
    (web / "extra.css").write_bytes(b"b" * 10)
    return web


def _budget(tmp_path: Path, data: dict[str, Any]) -> Path:
    path = tmp_path / "budget.json"
    path.write_text(json.dumps(data), encoding="utf-8")
    return path


def test_check_without_startup_budget(tmp_path: Path) -> None:
    results, missing = bb.check(_web(tmp_path), {"files_gzip": {"main\\.js": 5000}})
    assert missing == []
    assert [r.name for r in results] == ["main.js (gzip)"]


def test_check_startup_reports_missing_patterns_once(tmp_path: Path) -> None:
    budget = {
        "files_gzip": {"gone\\.js": 10},
        "startup_gzip": {"patterns": ["gone\\.js", "other\\.js", "main\\.js"], "max": 5000},
        "groups_raw": {"css": {"pattern": "\\.css$", "max": 5}},
    }
    results, missing = bb.check(_web(tmp_path), budget)
    assert missing == ["gone\\.js", "other\\.js"]
    names = [r.name for r in results]
    assert names == ["startup total (gzip)", "css (raw)"]
    assert results[1].actual == 10 and not results[1].ok


def test_summary_lists_missing_and_over() -> None:
    text = bb.summary([bb.Result("a", 5, 1), bb.Result("b", 1, 5)], ["x"])
    assert "| a | 5 | 1 | over |" in text
    assert "| b | 1 | 5 | ok |" in text
    assert "| `x` | missing | | fail |" in text


def test_check_apk_not_a_file(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert bb.check_apk(tmp_path / "none.apk", {}) == 1
    assert "is not a file" in capsys.readouterr().out


def test_check_apk_without_budget(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    apk = tmp_path / "a.apk"
    apk.write_bytes(b"x" * 10)
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    assert bb.check_apk(apk, {}) == 0
    assert "report only" in capsys.readouterr().out
    assert "a.apk: 10 bytes\n" in summary.read_text(encoding="utf-8")


def test_check_apk_within_and_over_budget(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    apk = tmp_path / "a.apk"
    apk.write_bytes(b"x" * 10)
    assert bb.check_apk(apk, {"apk_bytes": 100}) == 0
    assert "10 of 100 bytes" in capsys.readouterr().out
    assert bb.check_apk(apk, {"apk_bytes": 5}) == 1
    assert "::error::bundle budget exceeded" in capsys.readouterr().out


def test_check_apk_summary_with_limit(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    apk = tmp_path / "a.apk"
    apk.write_bytes(b"x" * 10)
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    assert bb.check_apk(apk, {"apk_bytes": 100}) == 0
    assert "of 100" in summary.read_text(encoding="utf-8")


def test_main_apk(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    apk = tmp_path / "a.apk"
    apk.write_bytes(b"x")
    budget = _budget(tmp_path, {"apk_bytes": 10})
    assert bb.main(["--apk", str(apk), "--budget", str(budget)]) == 0


def test_main_requires_directory(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    budget = _budget(tmp_path, {})
    assert bb.main(["--budget", str(budget)]) == 1
    assert bb.main([str(tmp_path / "nope"), "--budget", str(budget)]) == 1
    assert "is not a directory" in capsys.readouterr().out


def test_main_web_ok_and_failing(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    web = _web(tmp_path)
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    good = _budget(tmp_path, {"files_gzip": {"main\\.js": 5000}})
    assert bb.main([str(web), "--budget", str(good)]) == 0
    assert "Bundle budget" in summary.read_text(encoding="utf-8")
    bad = _budget(
        tmp_path,
        {"files_gzip": {"main\\.js": 1, "gone\\.js": 5}, "groups_raw": {"z": {"pattern": "zzz", "max": 0}}},
    )
    assert bb.main([str(web), "--budget", str(bad)]) == 1
    out = capsys.readouterr().out
    assert "bundle budget exceeded" in out
    assert "no file matches gone" in out


def test_main_without_summary_env(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    web = _web(tmp_path)
    budget = _budget(tmp_path, {"files_gzip": {"main\\.js": 0}})
    assert bb.main([str(web), "--budget", str(budget)]) == 1


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 1
