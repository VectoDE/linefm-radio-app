"""Coverage tests for tool/ci/mobile_scan_gate.py edge cases and CLI."""

from __future__ import annotations

import datetime as dt
import importlib.util
import json
import runpy
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "ci" / "mobile_scan_gate.py"
_spec = importlib.util.spec_from_file_location("msg_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
msg = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = msg
_spec.loader.exec_module(msg)


def test_mobsf_rejects_non_object() -> None:
    with pytest.raises(ValueError, match="not a JSON object"):
        msg.mobsf_findings([])


def test_mobsf_rejects_non_list_section() -> None:
    with pytest.raises(ValueError, match="section high is not a list"):
        msg.mobsf_findings({"high": "x"})


def test_mobsf_skips_items_without_title() -> None:
    data = {"high": [{"title": ""}, {"title": 3}, "text", {"title": "ok"}], "warning": None}
    assert msg.mobsf_findings(data) == [msg.Finding("mobsf", "ok", "high")]


def test_apkleaks_rejects_non_object_and_non_list() -> None:
    with pytest.raises(ValueError, match="not a JSON object"):
        msg.apkleaks_findings("x")
    with pytest.raises(ValueError, match="results is not a list"):
        msg.apkleaks_findings({"results": {"a": 1}})


def test_apkleaks_filters_entries() -> None:
    data = {
        "results": [
            "junk",
            {"name": "LinkFinder", "matches": ["http://a"]},
            {"name": "Key", "matches": "oops"},
            {"name": 3, "matches": []},
            {"name": "Secret", "matches": ["a", "b"]},
        ]
    }
    assert [f.ident for f in msg.apkleaks_findings(data)] == ["Secret:a", "Secret:b"]


def test_read_allowlist_missing_file(tmp_path: Path) -> None:
    assert msg.read_allowlist(tmp_path / "none", dt.date(2026, 1, 1)) == set()


def _files(tmp_path: Path, mobsf: dict, apkleaks: object | None, allow: str = "") -> list[str]:
    (tmp_path / "mobsf.json").write_text(json.dumps(mobsf), encoding="utf-8")
    if apkleaks is not None:
        (tmp_path / "leaks.json").write_text(json.dumps(apkleaks), encoding="utf-8")
    (tmp_path / "allow.tsv").write_text(allow, encoding="utf-8")
    return [
        "--mobsf", str(tmp_path / "mobsf.json"),
        "--apkleaks", str(tmp_path / "leaks.json"),
        "--allowlist", str(tmp_path / "allow.tsv"),
    ]


def test_main_clean_run_without_apkleaks_file(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    args = _files(tmp_path, {}, None)
    assert msg.main(args) == 0
    assert "0 finding(s)" in capsys.readouterr().out


def test_main_blocks_and_writes_summary(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    args = _files(
        tmp_path,
        {"high": [{"title": "Bad"}, {"title": "Known"}]},
        {"results": [{"name": "Secret", "matches": ["k"]}]},
        "mobsf\tKnown\t2099-01-01\tbecause\n",
    )
    assert msg.main([*args, "--today", "2026-12-02"]) == 1
    out = capsys.readouterr().out
    assert "mobsf (high, blocking): Bad" in out
    assert "mobsf (high, allowlisted): Known" in out
    assert "apkleaks (medium, blocking): Secret:k" in out
    assert "::error::" in out
    assert "Android scan gate" in summary.read_text(encoding="utf-8")


def test_main_ignores_empty_apkleaks_file(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    args = _files(tmp_path, {}, None)
    (tmp_path / "leaks.json").write_text("", encoding="utf-8")
    assert msg.main(args) == 0


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    args = _files(tmp_path, {}, None)
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    monkeypatch.setattr("sys.argv", ["x", *args])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
