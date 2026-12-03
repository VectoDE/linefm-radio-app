"""Coverage tests for tool/perf/start_budget.py (Android paths, rendering, CLI)."""

from __future__ import annotations

import importlib.util
import json
import runpy
import sys
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "perf" / "start_budget.py"
_spec = importlib.util.spec_from_file_location("sb_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
sb = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = sb
_spec.loader.exec_module(sb)


def _android(first_frame: float | None) -> dict[str, Any]:
    marks = {} if first_frame is None else {"first-frame": first_frame}
    return {"results": [{"marksMs": marks}, {"warmup": True, "marksMs": {"first-frame": 1}}]}


def _write(root: Path, name: str, data: Any) -> None:
    (root / name).write_text(json.dumps(data), encoding="utf-8")


def test_find_skips_directories_with_the_name(tmp_path: Path) -> None:
    (tmp_path / "x.json").mkdir()
    assert sb.find(tmp_path, "x.json") is None


def test_android_without_absolute_limit_or_baseline(tmp_path: Path) -> None:
    _write(tmp_path, "android-start-current.json", _android(100))
    checks, skipped = sb.evaluate(tmp_path, {})
    assert checks == []
    assert "android-start-baseline.json" in skipped


def test_android_baseline_without_first_frame(tmp_path: Path) -> None:
    _write(tmp_path, "android-start-current.json", _android(100))
    _write(tmp_path, "android-start-baseline.json", _android(None))
    checks, _ = sb.evaluate(tmp_path, {"android_first_frame_ms": 200})
    assert [c.name for c in checks] == [
        "Android: launch to first frame (ms), absolute",
        "Android: baseline has no first-frame value",
    ]
    assert not checks[1].ok


def test_android_current_without_first_frame(tmp_path: Path) -> None:
    _write(tmp_path, "android-start-current.json", _android(None))
    checks, _ = sb.evaluate(tmp_path, {})
    assert checks[0].name == "Android: current build reached the first frame"
    assert not checks[0].ok


def test_android_against_baseline(tmp_path: Path) -> None:
    _write(tmp_path, "android-start-current.json", _android(110))
    _write(tmp_path, "android-start-baseline.json", _android(100))
    checks, _ = sb.evaluate(tmp_path, {"android_first_frame_regression_factor": 1.2})
    assert checks[0].limit == pytest.approx(120)
    assert checks[0].ok
    assert "baseline 100 ms x 1.2" == checks[0].note


def test_render_result_kinds() -> None:
    checks = [
        sb.Check("reported", 5, None, gate=False),
        sb.Check("reached", 5, 10, gate=False),
        sb.Check("missed", 50, 10, gate=False),
        sb.Check("no value", None, 10, gate=False),
        sb.Check("fine", 5, 10, "note"),
        sb.Check("over", 50, 10),
        sb.Check("empty", None, None),
    ]
    text = sb.render(checks, [])
    assert "| reported | 5.00 | - | reported |" in text
    assert "| reached | 5.00 | 10 | goal reached |" in text
    assert "| missed | 50 | 10 | goal not reached |" in text
    assert "| no value | n/a | 10 | goal not reached |" in text
    assert "| fine | 5.00 | 10 (note) | ok |" in text
    assert "| over | 50 | 10 | OVER |" in text
    assert "Not present" not in text
    assert "Not present, checks skipped: a, b" in sb.render([], ["a", "b"])


def test_main_summary_and_exit_codes(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    budget = tmp_path / "budget.json"
    budget.write_text(json.dumps({"android_first_frame_ms": 200}), encoding="utf-8")
    data = tmp_path / "data"
    data.mkdir()
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    assert sb.main([str(data), "--budget", str(budget)]) == 1
    assert "No measurement files found" in capsys.readouterr().err
    _write(data, "android-start-current.json", _android(100))
    assert sb.main([str(data), "--budget", str(budget)]) == 0
    assert "## Start-time budget" in summary.read_text(encoding="utf-8")
    _write(data, "android-start-current.json", _android(500))
    assert sb.main([str(data), "--budget", str(budget)]) == 1


def test_main_without_summary_env(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    budget = tmp_path / "budget.json"
    budget.write_text("{}", encoding="utf-8")
    assert sb.main([str(tmp_path), "--budget", str(budget)]) == 1


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    budget = tmp_path / "budget.json"
    budget.write_text("{}", encoding="utf-8")
    monkeypatch.setattr("sys.argv", ["x", str(tmp_path), "--budget", str(budget)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 1
