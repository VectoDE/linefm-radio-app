"""Coverage tests for the repository scan of tool/check_no_issue_refs.py.

The forbidden words and reference shapes are assembled from pieces so that this file
does not trip the check it tests.
"""

from __future__ import annotations

import importlib.util
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_no_issue_refs.py"
_spec = importlib.util.spec_from_file_location("cnir_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
cnir = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cnir)

WORD = "iss" + "ue"
BARE = "see #" + "12"
AUDIT = "listed (A" + "-12)"


def test_tracked_files_splits_git_output(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(cnir.subprocess, "check_output", lambda _cmd: b"a.txt\0b.md\0")
    assert cnir.tracked_files() == ["a.txt", "b.md"]


def test_catalog_ids_skips_unreadable_markdown(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.chdir(tmp_path)
    (tmp_path / "ok.md").write_text('<a id="aa-1"></a>', encoding="utf-8")
    (tmp_path / "bad.md").write_bytes(b"\xff\xfe")
    ids = cnir.catalog_ids(["ok.md", "bad.md", "gone.md", "plain.txt"])
    assert ids == frozenset({"AA-1"})


def _repo(tmp_path: Path, monkeypatch: pytest.MonkeyPatch, files: dict[str, bytes | None]) -> None:
    for name, data in files.items():
        if data is not None:
            target = tmp_path / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(cnir, "tracked_files", lambda: list(files))
    monkeypatch.setattr(cnir, "SKIP_FILES", {"skipped.txt"})


def test_main_clean(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        {
            "skipped.txt": f"{WORD} {BARE}".encode(),
            "binary.dat": b"a\0b",
            "latin.txt": b"\xff\xfe",
            "gone.txt": None,
            "lib/l10n/gen/x.txt": WORD.encode(),
            "LICENSE.txt": f"the {WORD}".encode(),
            "data.json": AUDIT.encode(),
            "ok.md": ("# A" + "1 heading\n\nSee (A" + "1) here.\n").encode(),
            "plain.txt": b"nothing to see\n",
        },
    )
    assert cnir.main() == 0
    assert "No references" in capsys.readouterr().out


def test_main_reports_every_kind(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        {
            "word.txt": f"a stale {WORD} here".encode(),
            "audit.txt": AUDIT.encode(),
            "bare.txt": BARE.encode(),
        },
    )
    assert cnir.main() == 1
    captured = capsys.readouterr()
    assert "word.txt:1: [word]" in captured.out
    assert "audit.txt:1: [audit]" in captured.out
    assert "bare.txt:1: [bare]" in captured.out
    assert "3 reference(s)" in captured.err


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr("subprocess.check_output", lambda *_a, **_k: b"")
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
