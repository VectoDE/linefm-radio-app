"""Coverage tests for the repository scan of tool/check_english_code.py."""

from __future__ import annotations

import importlib.util
import io
import runpy
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_english_code.py"
_spec = importlib.util.spec_from_file_location("cec_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
cec = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cec)


def test_tracked_files_splits_git_output(monkeypatch: pytest.MonkeyPatch) -> None:
    seen: list[list[str]] = []

    def fake(cmd: list[str], **_kwargs: object) -> bytes:
        seen.append(cmd)
        return "a.dart\0b/c.py\0".encode()

    monkeypatch.setattr(cec.subprocess, "check_output", fake)
    assert cec.tracked_files() == ["a.dart", "b/c.py"]
    assert seen[0][:2] == ["git", "ls-files"]


def test_english_test_description_passes() -> None:
    assert cec.check_code("test/a_test.dart", "test('shows the title', () {});\n") == []


def _setup(tmp_path: Path, monkeypatch: pytest.MonkeyPatch, files: dict[str, str | None]) -> None:
    (tmp_path / "tool").mkdir()
    (tmp_path / "tool" / "wiki_map.json").write_text(
        '{"moved": {"docs/Einrichtung.md": "x"}}', encoding="utf-8"
    )
    for name, text in files.items():
        if text is not None:
            target = tmp_path / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8")
    monkeypatch.setattr(cec, "ROOT", tmp_path)
    monkeypatch.setattr(cec, "tracked_files", lambda: list(files))


def test_main_clean(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _setup(
        tmp_path,
        monkeypatch,
        {
            "README.md": "# Wecker",
            "docs/Einrichtung.md": "moved stub",
            "lib/l10n/app.dart": "// Laedt nur die Sender\n",
            "lib/gone.dart": None,
            "lib/ok.dart": "// loads stations\n",
        },
    )
    assert cec.main() == 0
    assert "File names and code are English." in capsys.readouterr().out


def test_main_reports_findings(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _setup(
        tmp_path,
        monkeypatch,
        {
            "lib/wecker.dart": "// fine\n",
            "lib/bad.dart": "// Laedt nur die Sender\n",
            "android/app/Main.kt": "// Laedt nur die Sender\n",
            "lib/binary.dart": None,
        },
    )
    (tmp_path / "lib").mkdir(exist_ok=True)
    (tmp_path / "lib" / "latin.dart").write_bytes(b"\xff\xfe")
    monkeypatch.setattr(cec, "tracked_files", lambda: [
        "lib/wecker.dart", "lib/bad.dart", "android/app/Main.kt", "lib/latin.dart",
    ])
    assert cec.main() == 1
    captured = capsys.readouterr()
    assert "lib/wecker.dart: [name wecker]" in captured.out
    assert "lib/bad.dart:1: [word" in captured.out
    assert "android/app/Main.kt:1" in captured.out
    assert "finding(s)" in captured.err


def test_main_without_reconfigure(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    _setup(tmp_path, monkeypatch, {"README.md": "x"})
    monkeypatch.setattr(sys, "stdout", io.StringIO())
    assert cec.main() == 0


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("subprocess.check_output", lambda *_a, **_k: b"README.md\0")
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
