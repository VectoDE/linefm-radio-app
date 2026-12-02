"""Coverage tests for tool/subset_fonts.py (with a fake fontTools) and tool/trustpilot_readme.py."""

from __future__ import annotations

import importlib
import importlib.util
import io
import runpy
from pathlib import Path
from types import SimpleNamespace
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str) -> Any:
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


sf = _load("subset_fonts_cov", "tool/subset_fonts.py")
tr = _load("trustpilot_readme_cov", "tool/trustpilot_readme.py")


class _FakeFont:
    def __init__(self, path: str, recalcTimestamp: bool) -> None:
        self.path = path
        self.kept: list[int] = []

    def getBestCmap(self) -> dict[int, str]:
        return {0x41: "A", 0x915: "ka", 0xE4: "adieresis"}

    def save(self, out: io.BytesIO) -> None:
        out.write(b"font:" + ",".join(str(c) for c in self.kept).encode())


class _FakeSubsetter:
    def __init__(self, options: Any) -> None:
        self.options = options
        self.unicodes: list[int] = []
        self.font: _FakeFont | None = None

    def populate(self, unicodes: list[int]) -> None:
        self.unicodes = unicodes

    def subset(self, font: _FakeFont) -> None:
        font.kept = self.unicodes


def _fake_fonttools(monkeypatch: pytest.MonkeyPatch) -> None:
    modules = {
        "fontTools.subset": SimpleNamespace(Options=lambda: SimpleNamespace(), Subsetter=_FakeSubsetter),
        "fontTools.ttLib": SimpleNamespace(TTFont=_FakeFont),
    }
    real = importlib.import_module
    monkeypatch.setattr(sf.importlib, "import_module", lambda name: modules.get(name) or real(name))


def test_subset_drops_devanagari(monkeypatch: pytest.MonkeyPatch) -> None:
    _fake_fonttools(monkeypatch)
    assert sf.subset(Path("x.ttf")) == f"font:{0x41},{0xE4}".encode()


def _fake_paths(tmp_path: Path, monkeypatch: pytest.MonkeyPatch, target_files: bool) -> None:
    source = tmp_path / "source"
    target = tmp_path / "target"
    source.mkdir()
    target.mkdir()
    for name in sf.FONTS:
        (source / name).write_bytes(b"source")
        if target_files:
            (target / name).write_bytes(f"font:{0x41},{0xE4}".encode())
    monkeypatch.setattr(sf, "SOURCE", source)
    monkeypatch.setattr(sf, "TARGET", target)
    _fake_fonttools(monkeypatch)


def test_main_writes_subsets(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _fake_paths(tmp_path, monkeypatch, target_files=False)
    assert sf.main([]) == 0
    assert (tmp_path / "target" / sf.FONTS[0]).read_bytes().startswith(b"font:")
    assert "-> " in capsys.readouterr().out


def test_main_check_current(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    _fake_paths(tmp_path, monkeypatch, target_files=True)
    assert sf.main(["--check"]) == 0


def test_main_check_stale(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _fake_paths(tmp_path, monkeypatch, target_files=True)
    (tmp_path / "target" / sf.FONTS[1]).write_bytes(b"old")
    assert sf.main(["--check"]) == 1
    assert sf.FONTS[1] in capsys.readouterr().err
    (tmp_path / "target" / sf.FONTS[0]).unlink()
    assert sf.main(["--check"]) == 1


def test_subset_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    """Running the module as a script reaches main; --help ends it before any font work."""
    monkeypatch.setattr("sys.argv", ["x", "--help"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "subset_fonts.py"), run_name="__main__")
    assert exc.value.code == 0


def _readme_root(tmp_path: Path, url: str | None) -> Path:
    text = f"# T\n{tr.START}\n{tr.END}\n"
    for name in tr.READMES:
        (tmp_path / name).write_text(text, encoding="utf-8")
    if url is not None:
        (tmp_path / "config").mkdir()
        (tmp_path / tr.CONFIG).write_text(f"profileUrl: {url}\n", encoding="utf-8")
    return tmp_path


def test_check_reports_a_badge_that_must_be_removed(tmp_path: Path) -> None:
    root = _readme_root(tmp_path, None)
    for name, label in tr.READMES.items():
        path = root / name
        path.write_text(
            tr.render(path.read_text(encoding="utf-8"), "https://www.trustpilot.com/review/a.de", label) or "",
            encoding="utf-8",
        )
    found = tr.check(root)
    assert len(found) == 2 and all("must hold no badge" in f for f in found)


def test_main_in_sync_and_out_of_sync(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(tr, "ROOT", tmp_path)
    monkeypatch.setattr(tr, "check", lambda root=tmp_path, write=False: [])
    assert tr.main([]) == 0
    assert "in sync" in capsys.readouterr().out
    monkeypatch.setattr(tr, "check", lambda root=tmp_path, write=False: ["bad"])
    assert tr.main(["--write"]) == 1
    assert "trustpilot_readme: bad" in capsys.readouterr().err


def test_trustpilot_entry_point() -> None:
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "trustpilot_readme.py"), run_name="__main__")
    assert exc.value.code == 0
