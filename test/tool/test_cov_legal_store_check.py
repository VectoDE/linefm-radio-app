"""Coverage tests for tool/legal_store_check.py (command line flow)."""

from __future__ import annotations

import importlib.util
import json
import runpy
import zipfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "legal_store_check.py"
_spec = importlib.util.spec_from_file_location("lsc_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
lsc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(lsc)

REGISTRY = {
    "placeholders": {
        "NAME": {"required": True},
        "OPT": {"required": False},
        "TEL": {"required": False, "required_if": "telemetry"},
    }
}


def _repo(tmp_path: Path, de: str, en: str | None = None) -> Path:
    legal = tmp_path / "assets" / "legal"
    legal.mkdir(parents=True)
    (legal / "placeholders.json").write_text(json.dumps(REGISTRY), encoding="utf-8")
    for lang, text in (("de", de), ("en", en if en is not None else de)):
        (legal / lang).mkdir()
        for kind in lsc.KINDS:
            (legal / lang / f"{kind}.json").write_text(text, encoding="utf-8")
    return tmp_path


def test_requirement_without_condition_is_met() -> None:
    assert lsc.requirement_met(None, set()) is True


def test_texts_from_aab_reads_all_files(tmp_path: Path) -> None:
    aab = tmp_path / "a.aab"
    with zipfile.ZipFile(aab, "w") as z:
        for lang in lsc.LANGS:
            for kind in lsc.KINDS:
                z.writestr(f"{lsc.AAB_PREFIX}/{lang}/{kind}.json", '{"a": "b"}')
    texts = lsc.texts_from_aab(aab)
    assert sorted(texts) == ["de/legal_notice.json", "de/privacy.json",
                             "en/legal_notice.json", "en/privacy.json"]


def test_texts_from_aab_missing_entry(tmp_path: Path) -> None:
    aab = tmp_path / "a.aab"
    with zipfile.ZipFile(aab, "w") as z:
        z.writestr("other", "x")
    with pytest.raises(SystemExit, match="is missing in the AAB"):
        lsc.texts_from_aab(aab)


def test_main_clean_repo(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    root = _repo(tmp_path, '{"t": "no placeholders"}')
    assert lsc.main(["--root", str(root)]) == 0
    assert "telemetry: none" in capsys.readouterr().out


def test_main_open_required_placeholders(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    root = _repo(tmp_path, '{"t": "{{NAME}} {{OPT}}"}')
    assert lsc.main(["--root", str(root)]) == 1
    err = capsys.readouterr().err
    assert "de/privacy.json: NAME" in err
    assert "OPT" not in err


def test_main_provider_makes_optional_required(tmp_path: Path) -> None:
    root = _repo(tmp_path, '{"t": "{{TEL}}"}')
    assert lsc.main(["--root", str(root)]) == 0
    assert lsc.main(["--root", str(root), "--providers", "umami"]) == 1


def test_main_unknown_provider(tmp_path: Path) -> None:
    with pytest.raises(SystemExit, match="unknown providers: nope"):
        lsc.main(["--root", str(tmp_path), "--providers", "nope"])


def test_main_invalid_json_is_reported(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    root = _repo(tmp_path, "{broken")
    assert lsc.main(["--root", str(root)]) == 1
    assert "not valid JSON" in capsys.readouterr().err


def test_main_strict_files(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    root = _repo(tmp_path, "{}")
    (root / "SECURITY.md").write_text("contact {{MAIL}}", encoding="utf-8")
    assert lsc.main(["--root", str(root)]) == 1
    assert "SECURITY.md: MAIL" in capsys.readouterr().err


def test_main_strict_file_without_placeholders(tmp_path: Path) -> None:
    root = _repo(tmp_path, "{}")
    (root / "SECURITY.md").write_text("contact security@example.org", encoding="utf-8")
    assert lsc.main(["--root", str(root)]) == 0


def test_main_reads_texts_from_aab(tmp_path: Path) -> None:
    root = _repo(tmp_path, "{}")
    aab = tmp_path / "a.aab"
    with zipfile.ZipFile(aab, "w") as z:
        for lang in lsc.LANGS:
            for kind in lsc.KINDS:
                z.writestr(f"{lsc.AAB_PREFIX}/{lang}/{kind}.json", '{"a": "{{NAME}}"}')
    assert lsc.main(["--root", str(root), "--aab", str(aab)]) == 1


def test_main_fill_writes_values(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    root = _repo(tmp_path, '{"t": "{{NAME}}"}')
    monkeypatch.setenv("LEGAL_VALUES_JSON", json.dumps({"NAME": "Acme", "OPT": 3}))
    assert lsc.main(["--root", str(root), "--fill"]) == 0
    written = (root / "assets/legal/de/privacy.json").read_text(encoding="utf-8")
    assert "Acme" in written and "{{" not in written


def test_main_fill_without_values_leaves_open(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    root = _repo(tmp_path, '{"t": "{{NAME}}"}')
    monkeypatch.delenv("LEGAL_VALUES_JSON", raising=False)
    assert lsc.main(["--root", str(root), "--fill"]) == 1


def test_main_fill_rejects_non_object(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    root = _repo(tmp_path, "{}")
    monkeypatch.setenv("LEGAL_VALUES_JSON", "[1]")
    with pytest.raises(SystemExit, match="not a JSON object"):
        lsc.main(["--root", str(root), "--fill"])


def test_script_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    root = _repo(tmp_path, "{}")
    monkeypatch.setattr("sys.argv", ["x", "--root", str(root)])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
