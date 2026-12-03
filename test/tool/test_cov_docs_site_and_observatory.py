"""Coverage tests for tool/docs_site/hooks.py and tool/observatory_check.py."""

from __future__ import annotations

import importlib.util
import io
import json
import runpy
import urllib.error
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


hooks = _load("hooks_cov", "tool/docs_site/hooks.py")
obs = _load("obs_cov", "tool/observatory_check.py")
OBS_SCRIPT = ROOT / "tool" / "observatory_check.py"


def test_is_stub() -> None:
    assert hooks.is_stub(f"{hooks.STUB_MARKER} short")
    assert not hooks.is_stub("plain")
    assert not hooks.is_stub(hooks.STUB_MARKER + "x" * 700)


def test_on_page_markdown_rewrites_with_posix_path() -> None:
    page = SimpleNamespace(file=SimpleNamespace(src_path="de\\faq.md"))
    out = hooks.on_page_markdown("[r](../../README.md)", page, None, None)
    assert out == f"[r]({hooks.REPO}/blob/main/README.md)"


class _Files(list):
    def remove(self, item: Any) -> None:  # type: ignore[override]
        super().remove(item)


def _file(path: str, content: str | None) -> SimpleNamespace:
    return SimpleNamespace(src_path=path, content_string=content)


def test_on_files_drops_only_stubs() -> None:
    stub = _file("old.md", f"{hooks.STUB_MARKER} -> new.md")
    keep = _file("page.md", "# Page")
    image = _file("a.png", f"{hooks.STUB_MARKER}")
    empty = _file("empty.md", None)
    files = _Files([stub, keep, image, empty])
    assert hooks.on_files(files, None) == [keep, image, empty]


def test_on_files_with_no_files() -> None:
    assert hooks.on_files(_Files(), None) == []


class _Response(io.BytesIO):
    def __enter__(self) -> "_Response":
        return self

    def __exit__(self, *exc: object) -> None:
        self.close()


def test_scan_posts_and_parses(monkeypatch: pytest.MonkeyPatch) -> None:
    seen: dict[str, Any] = {}

    class _Opener:
        def open(self, request: Any, timeout: float) -> _Response:
            seen["url"] = request.full_url
            seen["method"] = request.get_method()
            seen["timeout"] = timeout
            return _Response(json.dumps({"grade": "A"}).encode())

    monkeypatch.setattr(obs, "_https_opener", _Opener)
    assert obs.scan("example.org", timeout=5) == {"grade": "A"}
    assert seen["method"] == "POST" and seen["timeout"] == 5
    assert seen["url"].endswith("?host=example.org")


@pytest.mark.parametrize("url", ["http://example.org/", "file:///etc/passwd", "ftp://example.org/"])
def test_https_opener_refuses_other_schemes(url: str) -> None:
    with pytest.raises(obs.urllib.error.URLError, match="unknown url type"):
        obs._https_opener().open(url, timeout=1)


def test_summary_without_details_and_with_problems() -> None:
    result = obs.Result("A", 90, 10, 1, "")
    text = obs.summary("h", result, ["bad"])
    assert "Details" not in text
    assert "- Problem: bad" in text
    with_url = obs.summary("h", obs.Result("A+", 100, 10, 0, "https://x"), [])
    assert "- Details: https://x" in with_url
    assert "Result: OK" in with_url


def _stub_scan(monkeypatch: pytest.MonkeyPatch, result: Any) -> None:
    monkeypatch.setattr(obs, "scan", lambda _host: {})
    monkeypatch.setattr(obs, "parse", lambda _payload: result)


def test_main_ok_writes_step_summary(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _stub_scan(monkeypatch, obs.Result("A+", 100, 10, 0, ""))
    out = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(out))
    assert obs.main(["https://example.org"]) == 0
    assert "MDN HTTP Observatory" in out.read_text(encoding="utf-8")
    assert "Result: OK" in capsys.readouterr().out


def test_main_reports_problems(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    _stub_scan(monkeypatch, obs.Result("C", 50, 5, 3, ""))
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    assert obs.main(["https://example.org", "--min-score", "90"]) == 1
    out = capsys.readouterr().out
    assert "::error::score 50 (grade C) is below 90" in out
    assert "3 Observatory test(s) failed" in out


def test_main_scan_failure(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    def boom(_host: str) -> dict[str, object]:
        raise urllib.error.URLError("offline")

    monkeypatch.setattr(obs, "scan", boom)
    assert obs.main(["https://example.org"]) == 2
    assert "::error::" in capsys.readouterr().out
    assert obs.main(["http://not-https.example"]) == 2


def test_observatory_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x", "http://bad"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(OBS_SCRIPT), run_name="__main__")
    assert exc.value.code == 2
