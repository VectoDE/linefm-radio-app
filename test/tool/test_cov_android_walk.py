"""Tests for tool/a11y/android_walk.py with a simulated adb device."""

from __future__ import annotations

import importlib.util
import json
import runpy
import subprocess
import sys
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "a11y" / "android_walk.py"
_spec = importlib.util.spec_from_file_location("android_walk_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
walk = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = walk
_spec.loader.exec_module(walk)

PKG = walk.PACKAGE


def node(desc: str = "", text: str = "", clickable: bool = True, bounds: str = "[0,0][200,200]",
         package: str = PKG) -> str:
    return (
        f'<node package="{package}" class="android.view.View" text="{text}" content-desc="{desc}" '
        f'clickable="{str(clickable).lower()}" checkable="false" enabled="true" bounds="{bounds}"/>'
    )


NAV = (
    node("Stations", bounds="[0,0][200,200]")
    + node("Player", bounds="[200,0][400,200]")
    + node("Settings", bounds="[400,0][600,200]")
)
CENTERS = {(100, 100): "Stations", (300, 100): "Player", (500, 100): "Settings"}


def screen(*nodes: str) -> str:
    return "<hierarchy>" + NAV + "".join(nodes) + "</hierarchy>"


class Device:
    """Fake adb: serves the current screen and follows taps, swipes and back."""

    def __init__(self, screens: dict[str, str], taps: dict[tuple[str, int, int], str],
                 start: str, size: str = "Physical size: 1080x2400\n",
                 scrolled: dict[str, str] | None = None) -> None:
        self.screens = screens
        self.taps = taps
        self.current = start
        self.stack: list[str] = []
        self.size = size
        self.scrolled = scrolled or {}
        self.commands: list[list[str]] = []

    def __call__(self, cmd: list[str], **_kwargs: Any) -> subprocess.CompletedProcess[bytes]:
        args = cmd[1:]
        self.commands.append(args)
        out = b""
        if args[:2] == ["exec-out", "cat"]:
            out = self.screens[self.current].encode()
        elif args[:3] == ["shell", "input", "tap"]:
            target = self.taps.get((self.current, int(args[3]), int(args[4])))
            if target is not None:
                self.stack.append(self.current)
                self.current = target
        elif args[:3] == ["shell", "input", "swipe"]:
            self.current = self.scrolled.get(self.current, self.current)
        elif args[:2] == ["shell", "wm"]:
            out = self.size.encode()
        elif args[:3] == ["shell", "input", "keyevent"]:
            self.current = self.stack.pop() if self.stack else self.current
        return subprocess.CompletedProcess(cmd, 0, stdout=out, stderr=b"")


@pytest.fixture(autouse=True)
def _no_sleep_and_fixed_density(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(walk.time, "sleep", lambda _seconds: None)
    monkeypatch.setattr(walk.tree_check, "density_via_adb", lambda _adb, _serial: 3.5)


def _install(monkeypatch: pytest.MonkeyPatch, device: Device) -> Device:
    monkeypatch.setattr(walk.subprocess, "run", device)
    return device


def _settings_device(scroll: bool = True) -> Device:
    settings = screen('<node package="de.linefm.app" content-desc="SETTINGS" clickable="false" '
                      'class="x" text="" checkable="false" enabled="true" bounds="[0,300][10,310]"/>')
    alarm_row = node("Alarm clock", bounds="[0,500][600,700]")
    screens = {
        "home": screen(),
        "player": screen(),
        "settings": settings,
        "settings-scrolled": settings.replace("</hierarchy>", alarm_row + "</hierarchy>"),
        "alarm": screen(),
    }
    taps = {}
    for current in ("home", "player", "settings", "settings-scrolled", "alarm"):
        taps[(current, 100, 100)] = "home"
        taps[(current, 300, 100)] = "player"
        taps[(current, 500, 100)] = "settings"
    taps[("settings-scrolled", 300, 600)] = "alarm"
    return Device(screens, taps, "home", scrolled={"settings": "settings-scrolled"} if scroll else {})


def test_usage_without_arguments(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    assert walk.main() == 2
    assert "Usage: android_walk.py" in capsys.readouterr().out


def test_node_name_and_focus_stops() -> None:
    assert walk.node_name({"content-desc": " Play ", "text": ""}) == "Play"
    assert walk.node_name({"content-desc": "", "text": "Label"}) == "Label"
    assert walk.node_name({}) == ""
    xml = screen(node("Own"), node("Foreign", package="other"), node("Quiet", clickable=False))
    names = [s["name"] for s in walk.focus_stops(xml)]
    assert names == ["Stations", "Player", "Settings", "Own"]


def test_full_walk_with_row_and_report(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    device = _install(monkeypatch, _settings_device())
    out = tmp_path / "walk"
    labels = ["Stations", "Player", "Settings>Alarm"]
    monkeypatch.setattr("sys.argv", ["x", "adb", "--out", str(out), *labels])
    assert walk.main() == 0
    text = capsys.readouterr().out
    assert "== Settings>Alarm" in text and "FAIL" not in text
    report = json.loads((out / "walk.json").read_text(encoding="utf-8"))
    assert [s["screen"] for s in report["screens"]] == labels
    assert report["screens"][0]["focusStops"]
    assert (out / "tree-stations.xml").is_file()
    assert list(out.glob("search-alarm-*.xml"))
    assert ["shell", "input", "keyevent", "KEYCODE_BACK"] in device.commands


def test_wm_size_fallback(monkeypatch: pytest.MonkeyPatch) -> None:
    device = _settings_device()
    device.size = ""
    _install(monkeypatch, device)
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations", "Settings>Alarm"])
    assert walk.main() == 0
    swipe = next(c for c in device.commands if c[:3] == ["shell", "input", "swipe"])
    assert swipe[3:5] == ["540", "1600"]


def test_missing_navigation_target_fails(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str], tmp_path: Path
) -> None:
    _install(monkeypatch, _settings_device())
    monkeypatch.setattr("sys.argv", ["x", "adb", "--out", str(tmp_path), "Stations", "Nowhere"])
    assert walk.main() == 1
    assert "Nowhere FAIL: navigation target not found" in capsys.readouterr().out
    report = json.loads((tmp_path / "walk.json").read_text(encoding="utf-8"))
    assert report["screens"][-1]["error"] == "navigation target not found"


def test_row_never_found_after_scrolling(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    _install(monkeypatch, _settings_device(scroll=False))
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations", "Settings>Alarm"])
    assert walk.main() == 1
    assert "Settings>Alarm FAIL" in capsys.readouterr().out


def test_unnamed_interactive_node_fails_the_walk(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    device = _settings_device()
    device.screens["home"] = screen(node("", bounds="[0,300][200,500]"))
    _install(monkeypatch, device)
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations"])
    assert walk.main() == 1
    assert "FAIL" in capsys.readouterr().out


def test_storage_notice_is_checked_and_dismissed(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    device = _settings_device()
    device.screens["notice"] = screen(node("Got it", bounds="[0,800][600,1000]"))
    device.taps[("notice", 300, 900)] = "home"
    device.current = "notice"
    _install(monkeypatch, device)
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations"])
    assert walk.main() == 0
    assert "== Storage notice" in capsys.readouterr().out


def test_storage_notice_without_clickable_button(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    device = _settings_device()
    device.screens["notice"] = screen(node("Got it", clickable=False))
    device.current = "notice"
    _install(monkeypatch, device)
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations"])
    assert walk.main() == 1
    assert "dismiss button not found" in capsys.readouterr().out


def test_node_with_unreadable_bounds_is_skipped(monkeypatch: pytest.MonkeyPatch) -> None:
    device = _settings_device()
    device.screens["home"] = "<hierarchy>" + node("Player", bounds="garbage") + NAV + "</hierarchy>"
    _install(monkeypatch, device)
    monkeypatch.setattr("sys.argv", ["x", "adb", "Stations", "Player"])
    assert walk.main() == 0


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 2


def test_import_fails_when_tree_check_cannot_be_loaded(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(importlib.util, "spec_from_file_location", lambda *_a, **_k: None)
    with pytest.raises(ImportError, match="cannot load android_tree_check.py"):
        runpy.run_path(str(SCRIPT), run_name="not_main")
