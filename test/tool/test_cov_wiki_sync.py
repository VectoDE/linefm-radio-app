"""Coverage tests for the entry points of tool/wiki_sync.py."""

from __future__ import annotations

import importlib.util
import json
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "wiki_sync.py"
_spec = importlib.util.spec_from_file_location("wiki_sync_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
ws = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ws)


def test_target_url_kinds() -> None:
    tracked = {"docs/a.md", "img/x.PNG", "dir/inner.txt"}
    assert ws.target_url("docs/a.md", tracked) == f"{ws.REPO_URL}/blob/{ws.BRANCH}/docs/a.md"
    assert ws.target_url("img/x.PNG", tracked) == f"{ws.REPO_URL}/raw/{ws.BRANCH}/img/x.PNG"
    assert ws.target_url("dir", tracked) == f"{ws.REPO_URL}/tree/{ws.BRANCH}/dir"
    assert ws.target_url("nowhere", tracked) is None


def test_git_files_splits_git_output(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ws.subprocess, "check_output", lambda _cmd, **_kwargs: b"a\0b/c.md\0")
    assert ws.git_files() == ["a", "b/c.md"]


def test_load_rules_and_moved(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    map_file = tmp_path / "map.json"
    map_file.write_text(json.dumps({"rules": [{"glob": "x"}], "moved": {"a": "b"}}), encoding="utf-8")
    monkeypatch.setattr(ws, "MAP_FILE", map_file)
    assert ws.load_rules() == [{"glob": "x"}]
    assert ws.load_moved() == {"a": "b"}
    map_file.write_text(json.dumps({"rules": []}), encoding="utf-8")
    assert ws.load_moved() == {}


@pytest.mark.parametrize(
    "argv",
    [[], ["other"], ["generate"], ["generate", "a", "b"]],
)
def test_main_usage(argv: list[str], capsys: pytest.CaptureFixture[str]) -> None:
    assert ws.main(argv) == 2
    assert "wiki_sync" in capsys.readouterr().out


def _stub_build(monkeypatch: pytest.MonkeyPatch, files: dict[str, str], problems: list[str]) -> None:
    monkeypatch.setattr(ws, "load_rules", lambda: [])
    monkeypatch.setattr(ws, "load_moved", lambda: {})
    monkeypatch.setattr(ws, "git_files", lambda: [])
    monkeypatch.setattr(ws, "build", lambda _rules, _read, _tracked, _moved: (files, problems))


def test_main_reports_problems(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    _stub_build(monkeypatch, {}, ["first", "second"])
    assert ws.main(["check"]) == 1
    assert capsys.readouterr().out.splitlines() == ["first", "second"]


def test_main_check_counts_pages(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    _stub_build(monkeypatch, {"Home.md": "h", "_Sidebar.md": "s", "Page.md": "p"}, [])
    assert ws.main(["check"]) == 0
    assert "complete: 1 pages" in capsys.readouterr().out


def test_main_generate_writes_files(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _stub_build(monkeypatch, {"Home.md": "h\n", "Page.md": "p\n"}, [])
    out = tmp_path / "wiki" / "nested"
    assert ws.main(["generate", str(out)]) == 0
    assert (out / "Page.md").read_text(encoding="utf-8") == "p\n"
    assert "2 wiki files written" in capsys.readouterr().out


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 2
