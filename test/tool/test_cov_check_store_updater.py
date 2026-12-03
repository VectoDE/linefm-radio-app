"""Coverage tests for tool/check_store_updater.py (configuration scan and CLI)."""

from __future__ import annotations

import importlib.util
import runpy
import zipfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_store_updater.py"
_spec = importlib.util.spec_from_file_location("csu_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
csu = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(csu)


def test_check_config_in_empty_root_reports_missing_workflows(tmp_path: Path) -> None:
    errors = csu.check_config(tmp_path)
    assert sorted(errors) == sorted(f"{rel}: missing" for rel in csu.BUILD_SWITCH_RULES)


def test_check_config_ignores_directories_and_example_without_flag(tmp_path: Path) -> None:
    (tmp_path / "packaging" / "snap" / "sub").mkdir(parents=True)
    (tmp_path / "config").mkdir()
    (tmp_path / "config/updater.example.yaml").write_text("enabled: false\n# note\n", encoding="utf-8")
    errors = csu.check_config(tmp_path)
    assert not any("example" in e for e in errors)
    assert not any("packaging/snap/sub" in e for e in errors)


def test_check_config_flags_enabled_example(tmp_path: Path) -> None:
    (tmp_path / "config").mkdir()
    (tmp_path / "config/updater.example.yaml").write_text("  enabled: true\n", encoding="utf-8")
    assert "config/updater.example.yaml: enabled must be false by default" in csu.check_config(tmp_path)


def test_scan_zip_skips_directory_entries(tmp_path: Path) -> None:
    archive = tmp_path / "a.zip"
    with zipfile.ZipFile(archive, "w") as z:
        z.writestr("dir/", b"")
        z.writestr("dir/file.bin", b"xx SUFeedURL xx")
    errors = csu.scan_zip(archive)
    assert len(errors) == 1 and "SUFeedURL" in errors[0]


def test_main_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert csu.main([]) == 2
    assert capsys.readouterr().out.strip()


def test_main_config_flag_uses_working_directory(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.chdir(tmp_path)
    assert csu.main(["--config"]) == 1
    assert "::error::.github/workflows/store-apple.yml: missing" in capsys.readouterr().out


def test_main_scans_paths_and_reports_missing(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    clean = tmp_path / "clean.bin"
    clean.write_bytes(b"nothing here")
    assert csu.main([str(clean)]) == 0
    assert "1 package path(s) scanned" in capsys.readouterr().out
    assert csu.main([str(tmp_path / "gone.bin")]) == 1
    assert "gone.bin: not found" in capsys.readouterr().out


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 2
