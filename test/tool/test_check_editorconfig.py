# -*- coding: utf-8 -*-
"""Tests for tool/check_editorconfig.py.

Run from the repository root:
  python -m pytest test/tool/test_check_editorconfig.py
"""
from __future__ import annotations

import importlib.util
import runpy
import subprocess
import sys
from pathlib import Path
from types import ModuleType

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_editorconfig.py"


def load() -> ModuleType:
    spec = importlib.util.spec_from_file_location("check_editorconfig", SCRIPT)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


cce = load()


def test_expand_braces() -> None:
    assert cce.expand("*.{kt,kts}") == ["*.kt", "*.kts"]
    assert cce.expand("[*.{a,b}]x") == ["[*.a]x", "[*.b]x"]
    assert cce.expand("*.dart") == ["*.dart"]


def test_matches_path_and_name_patterns() -> None:
    assert cce.matches("*", "lib/main.dart")
    assert cce.matches("*.md", "docs/CI.md")
    assert cce.matches("lib/**", "lib/app/app.dart")
    assert not cce.matches("lib/**", "tool/app.dart")
    assert not cce.matches("*.dart", "docs/CI.md")


def test_load_and_effective_sections() -> None:
    sections = [("*", {"charset": "utf-8", "trim_trailing_whitespace": "true"}),
                ("*.md", {"trim_trailing_whitespace": "false"})]
    assert cce.effective(sections, "a.txt")["trim_trailing_whitespace"] == "true"
    assert cce.effective(sections, "a.md")["trim_trailing_whitespace"] == "false"


def test_findings_newline_whitespace_and_crlf() -> None:
    sections = [("*", {"end_of_line": "lf", "insert_final_newline": "true",
                       "trim_trailing_whitespace": "true"})]
    assert cce.findings("ok.txt", b"a\nb\n", sections) == []
    assert cce.findings("endlos.txt", b"a\nb", sections) == ["insert_final_newline: missing final newline"]
    assert cce.findings("ws.txt", b"a  \nb\n", sections) == ["trim_trailing_whitespace: line 1"]
    assert cce.findings("crlf.txt", b"a\r\nb\n", sections) == ["end_of_line: expected LF"]
    assert cce.findings("leer.txt", b"", sections) == []


def test_findings_skips_binary() -> None:
    sections = [("*", {"charset": "utf-8", "insert_final_newline": "true"})]
    assert cce.findings("icon.png", b"\x89PNG\r\n\x1a\n\x00\x00", sections) == []


def test_findings_reports_non_utf8_text() -> None:
    sections = [("*", {"charset": "utf-8"})]
    assert cce.findings("latin.txt", "ä".encode("latin-1"), sections) == ["charset: not UTF-8"]


def git(root: Path, *args: str) -> None:
    subprocess.run(["git", "-C", str(root), *args], check=True, capture_output=True)


def test_main_checks_the_index(tmp_path: Path) -> None:
    (tmp_path / ".editorconfig").write_text(
        "root = true\n[*]\ninsert_final_newline = true\n", encoding="utf-8")
    (tmp_path / "good.txt").write_text("a\n", encoding="utf-8")
    (tmp_path / "bad.txt").write_text("a", encoding="utf-8")
    git(tmp_path, "init")
    git(tmp_path, "add", ".")
    assert cce.main(["--root", str(tmp_path)]) == 1


def test_main_is_clean_without_findings(tmp_path: Path) -> None:
    (tmp_path / ".editorconfig").write_text(
        "root = true\n[*]\ninsert_final_newline = true\n", encoding="utf-8")
    (tmp_path / "good.txt").write_text("a\n", encoding="utf-8")
    git(tmp_path, "init")
    git(tmp_path, "add", ".")
    assert cce.main(["--root", str(tmp_path)]) == 0


def test_main_fails_without_editorconfig(tmp_path: Path) -> None:
    assert cce.main(["--root", str(tmp_path)]) == 1


def test_load_skips_comments_and_blank_lines(tmp_path: Path) -> None:
    cfg = tmp_path / ".editorconfig"
    cfg.write_text("# Kommentar\n\n[*]\ninsert_final_newline = true\n", encoding="utf-8")
    assert cce.load(cfg) == [("*", {"insert_final_newline": "true"})]


def test_matches_star_stops_at_a_slash() -> None:
    assert cce.matches("lib/*", "lib/main.dart")
    assert not cce.matches("lib/*", "lib/app/main.dart")
    assert cce.matches("lib/**", "lib/app/main.dart")


def test_matches_question_mark_is_one_character() -> None:
    assert cce.matches("file?.txt", "file1.txt")
    assert not cce.matches("file?.txt", "file12.txt")


def test_main_guard_with_custom_editorconfig(tmp_path: Path, monkeypatch, capsys) -> None:
    repo = tmp_path / "repo"
    repo.mkdir()
    (repo / "good.txt").write_text("a\n", encoding="utf-8")
    git(repo, "init")
    git(repo, "add", ".")
    cfg = tmp_path / "custom.editorconfig"
    cfg.write_text("root = true\n[*]\ninsert_final_newline = true\n", encoding="utf-8")
    monkeypatch.setattr(
        sys, "argv", ["check_editorconfig.py", "--root", str(repo), "--editorconfig", str(cfg)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
    assert "checked 1 files: 0 finding(s)" in capsys.readouterr().out
