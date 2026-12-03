"""Coverage tests for tool/check_docs.py and tool/check_readme_fresh.py entry points."""

from __future__ import annotations

import importlib.util
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, file: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / "tool" / file)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


cd = _load("check_docs_cov", "check_docs.py")
crf = _load("check_readme_fresh_cov", "check_readme_fresh.py")


def test_index_without_readme(tmp_path: Path) -> None:
    (tmp_path / "docs" / "de").mkdir(parents=True)
    (tmp_path / "docs" / "en").mkdir(parents=True)
    (tmp_path / "docs/en/README.md").write_text("# En\n", encoding="utf-8")
    found = cd.check_index(tmp_path)
    assert found == ["docs/de/README.md: file is missing"]


def test_stub_without_target(tmp_path: Path) -> None:
    for lang in ("de", "en"):
        (tmp_path / "docs" / lang).mkdir(parents=True)
    (tmp_path / "docs/de/old.md").write_text(f"{cd.STUB_MARKER}\n", encoding="utf-8")
    assert cd.check_stubs(tmp_path) == ["docs/de/old.md: stub without a target"]


def test_main_clean_and_failing(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(cd, "check", lambda _root: [])
    assert cd.main() == 0
    assert "complete" in capsys.readouterr().out
    monkeypatch.setattr(cd, "check", lambda _root: ["a", "b"])
    assert cd.main() == 1
    captured = capsys.readouterr()
    assert captured.out == "a\nb\n"
    assert "2 finding(s)" in captured.err


def test_check_docs_entry_point() -> None:
    """Runs the script like the CI does; the repository documentation must be clean."""
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "check_docs.py"), run_name="__main__")
    assert exc.value.code == 0


def test_readme_fresh_main(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(crf, "check", lambda _root, _today: [])
    assert crf.main() == 0
    assert "READMEs are current." in capsys.readouterr().out
    monkeypatch.setattr(crf, "check", lambda _root, _today: ["stale"])
    assert crf.main() == 1
    assert "check_readme_fresh: stale" in capsys.readouterr().err


def test_readme_fresh_entry_point() -> None:
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "check_readme_fresh.py"), run_name="__main__")
    assert exc.value.code == 0
