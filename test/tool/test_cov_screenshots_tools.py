"""Coverage tests for tool/screenshots/store_formats.py and map_installer.py."""

from __future__ import annotations

import importlib.util
import json
import runpy
import subprocess
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SHOTS_DIR = ROOT / "tool" / "screenshots"


def _load(name: str, file: str) -> Any:
    spec = importlib.util.spec_from_file_location(name, SHOTS_DIR / file)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


sf = _load("store_formats_cov", "store_formats.py")
mi = _load("map_installer_cov", "map_installer.py")


def test_magick_prefers_first_binary(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(sf.shutil, "which", lambda name: f"/bin/{name}")
    assert sf.magick() == "/bin/magick"


def test_magick_falls_back_to_convert(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(sf.shutil, "which", lambda name: "/bin/convert" if name == "convert" else None)
    assert sf.magick() == "/bin/convert"


def test_magick_missing(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(sf.shutil, "which", lambda _name: None)
    with pytest.raises(SystemExit, match="ImageMagick"):
        sf.magick()


def test_render_reads_corner_and_resizes(monkeypatch: pytest.MonkeyPatch) -> None:
    calls: list[list[str]] = []

    def fake(cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[str]:
        calls.append(cmd)
        return subprocess.CompletedProcess(cmd, 0, stdout="srgb(1,2,3)\n", stderr="")

    monkeypatch.setattr(sf.subprocess, "run", fake)
    sf.render("magick", Path("in.png"), Path("out.png"), 100, 200)
    assert calls[0][-2:] == ["%[pixel:p{0,0}]", "info:"]
    assert "srgb(1,2,3)" in calls[1]
    assert "100x200" in calls[1]
    assert calls[1][-1] == "out.png"


def test_store_formats_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert sf.main([]) == 2
    assert "store_formats" in capsys.readouterr().out


def test_store_formats_main_renders_and_copies(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    here = tmp_path / "here"
    here.mkdir()
    (here / "store_formats.json").write_text(
        json.dumps(
            {
                "formats": [
                    {"id": "fit", "source": "android", "width": 10, "height": 20},
                    {"id": "raw", "source": "android", "mode": "copy"},
                    {"id": "other", "source": "linux", "mode": "copy"},
                ]
            }
        ),
        encoding="utf-8",
    )
    monkeypatch.setattr(sf, "HERE", here)
    monkeypatch.setattr(sf, "magick", lambda: "magick")
    rendered: list[tuple[Path, Path, int, int]] = []
    monkeypatch.setattr(
        sf, "render", lambda _b, s, t, w, h: rendered.append((s, t, w, h))
    )
    inventory = sf.shots.load_inventory()
    android = [p for p in sf.shots.curated(inventory) if p.startswith("android/")][0]
    captures = tmp_path / "caps"
    (captures / android).parent.mkdir(parents=True)
    (captures / android).write_bytes(b"png")
    out = tmp_path / "out"
    assert sf.main([str(captures), str(out)]) == 0
    assert "2 store images" in capsys.readouterr().out
    assert len(rendered) == 1 and rendered[0][2:] == (10, 20)
    copies = list((out / "raw").glob("*.png"))
    assert len(copies) == 1 and copies[0].read_bytes() == b"png"


def test_store_formats_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SHOTS_DIR / "store_formats.py"), run_name="__main__")
    assert exc.value.code == 2


def test_map_name() -> None:
    assert mi.map_name("01-willkommen-de-dark.png") == (
        "installer-windows/welcome__default__dark__de.png"
    )
    assert mi.map_name("linux-07-fehler-en-light.png") == (
        "installer-linux/finish__error__light__en.png"
    )
    assert mi.map_name("99-unknown-de-dark.png") is None
    assert mi.map_name("notes.txt") is None


def test_map_installer_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert mi.main(["only-one"]) == 2
    assert "map_installer" in capsys.readouterr().out


def test_map_installer_copies_matching_files(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    source = tmp_path / "src"
    source.mkdir()
    (source / "01-willkommen-de-dark.png").write_bytes(b"a")
    (source / "other.png").write_bytes(b"b")
    out = tmp_path / "out"
    assert mi.main([str(source), str(out)]) == 0
    assert (out / "installer-windows" / "welcome__default__dark__de.png").read_bytes() == b"a"
    assert "1 installer screenshots mapped" in capsys.readouterr().out


def test_map_installer_nothing_to_copy(tmp_path: Path) -> None:
    assert mi.main([str(tmp_path), str(tmp_path / "out")]) == 1


def test_map_installer_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x", str(tmp_path), str(tmp_path / "o")])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SHOTS_DIR / "map_installer.py"), run_name="__main__")
    assert exc.value.code == 1
