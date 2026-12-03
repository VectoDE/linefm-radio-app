"""Coverage tests for the command line of tool/screenshots/shots.py."""

from __future__ import annotations

import importlib.util
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "screenshots" / "shots.py"
_spec = importlib.util.spec_from_file_location("shots_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
shots = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(shots)

PNG_HEAD = (
    shots.PNG_SIGNATURE + b"\x00\x00\x00\rIHDR" + (4).to_bytes(4, "big") + (8).to_bytes(4, "big")
)


def _capture(root: Path, rel: str) -> None:
    target = root / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(PNG_HEAD + b"\x00" * 16)


def test_markdown_without_unexpected_files() -> None:
    report = {
        "found": 1,
        "expected": 2,
        "platforms": {"a": {"label": "A", "found": 1, "expected": 2}},
        "unexpected": [],
    }
    text = shots.coverage_markdown(report)
    assert "| A | 1 | 2 |" in text
    assert "Not in the inventory" not in text


def test_curate_into_existing_directory(tmp_path: Path) -> None:
    inventory = shots.load_inventory()
    out = tmp_path / "out"
    out.mkdir()
    (out / "stale.txt").write_text("x", encoding="utf-8")
    assert shots.curate(tmp_path / "empty", out, inventory) == []
    assert out.is_dir() and not (out / "stale.txt").exists()


def test_main_coverage_prints_and_writes_markdown(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    root = tmp_path / "shots"
    _capture(root, "web/odd__one__light__en.png")
    md = tmp_path / "cov.md"
    assert shots.main(["coverage", str(root), "--markdown", str(md)]) == 0
    assert "Screenshot coverage" in capsys.readouterr().out
    assert "Screenshot coverage" in md.read_text(encoding="utf-8")


def test_main_coverage_without_markdown(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    assert shots.main(["coverage", str(tmp_path)]) == 0
    assert "expected captures exist" in capsys.readouterr().out


def test_main_gallery(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    _capture(tmp_path, "web/odd__one__light__en.png")
    assert shots.main(["gallery", str(tmp_path)]) == 0
    assert "1 screenshots in" in capsys.readouterr().out
    assert (tmp_path / "index.html").is_file()


def test_main_curate(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    inventory = shots.load_inventory()
    first = shots.curated(inventory)[0]
    _capture(tmp_path / "in", first)
    out = tmp_path / "out"
    assert shots.main(["curate", str(tmp_path / "in"), str(out)]) == 0
    assert "1 curated screenshots" in capsys.readouterr().out
    assert len(list(out.glob("*.png"))) == 1


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x", "coverage", str(tmp_path)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
