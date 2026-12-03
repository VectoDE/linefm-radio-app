"""Coverage tests for the repository scans of tool/check_branding.py, tool/check_english_ci.py
and the command line of tool/a11y/xcresult_failures.py."""

from __future__ import annotations

import importlib.util
import json
import runpy
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str) -> Any:
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


branding = _load("check_branding_cov", "tool/check_branding.py")
english_ci = _load("check_english_ci_cov", "tool/check_english_ci.py")
xcresult = _load("xcresult_cov", "tool/a11y/xcresult_failures.py")

RETIRED = "jay" + "belife"


def _repo(tmp_path: Path, monkeypatch: pytest.MonkeyPatch, module: Any, files: dict[str, bytes | None]) -> None:
    for name, data in files.items():
        if data is not None:
            target = tmp_path / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(module, "tracked_files", lambda: list(files))


def test_branding_clean(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        branding,
        {
            "tool/font_fallback.lock.json": RETIRED.encode(),
            "lib/l10n/gen/x.dart": RETIRED.encode(),
            "binary.bin": b"a\0b",
            "latin.txt": b"\xff\xfe",
            "gone.txt": None,
            "ok.txt": b"fine\n",
        },
    )
    assert branding.main() == 0
    assert "No retired brand names" in capsys.readouterr().out


def test_branding_reports_findings(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        branding,
        {
            "doc.md": f"the {RETIRED} name\n".encode(),
            "lib/l10n/app_de.arb": b'{"a": "https://github.com/VectoDE"}\n',
        },
    )
    assert branding.main() == 1
    captured = capsys.readouterr()
    assert "doc.md:1: [retired]" in captured.out
    assert "app_de.arb:1: [url]" in captured.out
    assert "2 branding finding(s)" in captured.err


def test_branding_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("subprocess.check_output", lambda *_a, **_k: b"")
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "check_branding.py"), run_name="__main__")
    assert exc.value.code == 0


def test_english_ci_clean(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        english_ci,
        {
            "README.md": b"Wecker\n",
            ".github/workflows/gone.yml": None,
            ".github/workflows/latin.yml": b"\xff\xfe",
            ".github/workflows/ok.yml": b"name: build\n",
        },
    )
    assert english_ci.main() == 0
    assert "are English" in capsys.readouterr().out


def test_english_ci_reports_findings(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _repo(
        tmp_path,
        monkeypatch,
        english_ci,
        {".github/workflows/bad.yml": "name: Prüfung\n".encode()},
    )
    assert english_ci.main() == 1
    captured = capsys.readouterr()
    assert "[umlaut]" in captured.out
    assert "1 German text finding(s)" in captured.err


def test_english_ci_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("subprocess.check_output", lambda *_a, **_k: b"")
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "check_english_ci.py"), run_name="__main__")
    assert exc.value.code == 0


def test_xcresult_ignores_non_dict_nodes() -> None:
    tree = {
        "nodeType": "Test Case",
        "name": "case",
        "children": ["text", {"nodeType": "Failure Message", "name": "boom"}],
    }
    assert xcresult.failures(tree) == [("case", "boom")]
    text = xcresult.markdown({"testNodes": ["x", tree]})
    assert "1 failure message(s)" in text and "- `case`: boom" in text


def test_xcresult_main(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert xcresult.main(["x"]) == 2
    assert capsys.readouterr().err.strip()
    report = tmp_path / "r.json"
    report.write_text(json.dumps({"testNodes": []}), encoding="utf-8")
    assert xcresult.main(["x", str(report)]) == 0
    assert "no failure messages" in capsys.readouterr().out


def test_xcresult_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    report = tmp_path / "r.json"
    report.write_text("{}", encoding="utf-8")
    monkeypatch.setattr("sys.argv", ["x", str(report)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / "tool" / "a11y" / "xcresult_failures.py"), run_name="__main__")
    assert exc.value.code == 0
