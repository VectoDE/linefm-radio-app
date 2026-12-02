"""Coverage tests for the small command line parts of several tools."""

from __future__ import annotations

import importlib.util
import json
import runpy
import sys
import zipfile
from pathlib import Path
from typing import Any

import pytest

ROOT = Path(__file__).resolve().parents[2]


def _load(name: str, rel: str) -> Any:
    spec = importlib.util.spec_from_file_location(name, ROOT / rel)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


def _run_script(rel: str, argv: list[str], monkeypatch: pytest.MonkeyPatch) -> int:
    monkeypatch.setattr("sys.argv", [rel, *argv])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(ROOT / rel), run_name="__main__")
    code = exc.value.code
    return code if isinstance(code, int) else 1


pr_meta = _load("pr_meta_cov", "tool/ci/check_pr_meta.py")
competitors = _load("competitors_cov", "tool/perf/competitors_table.py")
file_lines = _load("file_lines_cov", "tool/check_file_lines.py")
shot_mode = _load("shot_mode_cov", "tool/check_screenshot_mode.py")
flathub = _load("flathub_cov", "tool/flathub_manifest.py")
notes_de = _load("notes_de_cov", "tool/release/release_notes_de.py")
changelog = _load("changelog_cov", "tool/release/changelog.py")
native_lgpl = _load("native_lgpl_cov", "tool/check_native_lgpl.py")
fastlane = _load("fastlane_cov", "tool/check_fastlane_structure.py")


# check_pr_meta


def test_pr_meta_main(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    monkeypatch.setenv("PR_TITLE", "feat(x): add a thing")
    monkeypatch.setenv("PR_BODY", "## Versionshinweis\nNeu: eine Sache.\n")
    assert pr_meta.main() == 0
    monkeypatch.setenv("PR_TITLE", "nonsense")
    assert pr_meta.main() == 1
    assert "::error::Title must follow Conventional Commits" in capsys.readouterr().out


def test_pr_meta_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PR_TITLE", "docs: update")
    monkeypatch.delenv("PR_BODY", raising=False)
    assert _run_script("tool/ci/check_pr_meta.py", [], monkeypatch) == 0


# competitors_table


def _scores(value: int) -> dict[str, Any]:
    row = {c: value for c in competitors.CATEGORIES}
    return {"mobile": dict(row), "desktop": dict(row)}


def test_competitors_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert competitors.main(["x"]) == 2
    assert capsys.readouterr().out.strip()


def test_competitors_summary_file(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    (tmp_path / "linefm-gate.json").write_text(json.dumps({"scores": _scores(100)}), encoding="utf-8")
    summary = tmp_path / "summary.md"
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    assert competitors.main(["x", str(tmp_path)]) == 0
    assert "level with or ahead" in summary.read_text(encoding="utf-8")
    assert "Competitor comparison" in capsys.readouterr().out


def test_competitors_missing_reference_message(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    assert competitors.main(["x", str(tmp_path)]) == 1
    assert "no linefm-gate.json" in capsys.readouterr().out


def test_competitors_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GITHUB_STEP_SUMMARY", raising=False)
    assert _run_script("tool/perf/competitors_table.py", [str(tmp_path)], monkeypatch) == 1


# check_file_lines


def test_file_lines_tracked_files(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(file_lines.subprocess, "check_output", lambda _cmd: b"lib/a.dart\0test/b.dart\0")
    assert file_lines.tracked_files() == ["lib/a.dart", "test/b.dart"]


def test_file_lines_main(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    long_file = tmp_path / "lib" / "long.dart"
    long_file.parent.mkdir()
    long_file.write_text("x\n" * (file_lines.LIMIT + 1), encoding="utf-8")
    short_file = tmp_path / "lib" / "short.dart"
    short_file.write_text("x\n", encoding="utf-8")
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(file_lines, "tracked_files", lambda: ["lib/long.dart", "lib/short.dart"])
    assert file_lines.main() == 1
    out = capsys.readouterr().out
    assert f"lib/long.dart: {file_lines.LIMIT + 1} lines" in out
    assert "1 file(s) above" in out
    monkeypatch.setattr(file_lines, "tracked_files", lambda: ["lib/short.dart"])
    assert file_lines.main() == 0


def test_file_lines_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    assert _run_script("tool/check_file_lines.py", [], monkeypatch) == 0


# check_screenshot_mode


def test_screenshot_mode_zip_with_directory_entry(tmp_path: Path) -> None:
    archive = tmp_path / "a.zip"
    with zipfile.ZipFile(archive, "w") as z:
        z.writestr("dir/", b"")
        z.writestr("dir/x.bin", b"Demo Track")
    errors = shot_mode.scan_zip(archive)
    assert len(errors) == 1 and "Demo Track" in errors[0]


def test_screenshot_mode_main(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.chdir(tmp_path)
    assert shot_mode.main([]) == 2
    assert capsys.readouterr().out.strip()
    expected = shot_mode.check_config(tmp_path)
    assert shot_mode.main(["--config"]) == (1 if expected else 0)
    clean = tmp_path / "clean.bin"
    clean.write_bytes(b"nothing")
    assert shot_mode.main([str(clean)]) == 0
    assert shot_mode.main([str(tmp_path / "gone")]) == 1


def test_screenshot_mode_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    assert _run_script("tool/check_screenshot_mode.py", [], monkeypatch) == 2


# flathub_manifest

SHA = "a" * 40
MANIFEST = "tag: 3.0.0 # flutter-version\ntag: v0 # release-tag\nrun: flutter build linux --release\n"
FVMRC = json.dumps({"flutter": "3.0.0"})


def test_flathub_rejects_bad_tag_and_build_count() -> None:
    with pytest.raises(flathub.ManifestError, match="not a version tag"):
        flathub.prepare(MANIFEST, FVMRC, SHA, "1.2.3")
    with pytest.raises(flathub.ManifestError, match="exactly one 'flutter build linux"):
        flathub.prepare(MANIFEST.replace("run: flutter build linux --release\n", ""), FVMRC, SHA, "v1.2.3")


def test_flathub_release_and_proposal() -> None:
    release = flathub.prepare(MANIFEST, FVMRC, SHA, "v1.2.3")
    assert "tag: v1.2.3" in release and "--build-name=1.2.3" in release
    assert "tag: v" not in flathub.prepare(MANIFEST, FVMRC, SHA)


def test_flathub_main_and_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    source = tmp_path / "flatpak-flutter.yml"
    source.write_text(MANIFEST, encoding="utf-8")
    fvmrc = tmp_path / ".fvmrc"
    fvmrc.write_text(FVMRC, encoding="utf-8")
    monkeypatch.setattr(flathub, "SOURCE", source)
    monkeypatch.setattr(flathub, "FVMRC", fvmrc)
    out = tmp_path / "out"
    assert flathub.main(["--out", str(out), "--commit", SHA]) == 0
    assert (out / "flatpak-flutter.yml").is_file()
    assert flathub.main(["--out", str(out), "--commit", "short"]) == 1
    assert _run_script("tool/flathub_manifest.py", ["--out", str(out), "--commit", "short"], monkeypatch) == 1


# release notes and changelog


def test_release_notes_entry_none_for_foreign_titles() -> None:
    assert notes_de.entry({"title": "not conventional"}) == (None, None)
    assert notes_de.entry({}) == (None, None)


def test_release_notes_main_with_and_without_shas(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    prs = [
        {"title": "feat(a): add x", "body": "## Versionshinweis\nNeu: x.\n", "mergeCommit": {"oid": "1"}},
        {"title": "fix(a): fix y", "body": "## Versionshinweis\nBehoben: y.\n", "mergeCommit": {"oid": "2"}},
    ]
    data = tmp_path / "prs.json"
    data.write_text(json.dumps(prs), encoding="utf-8")
    shas = tmp_path / "shas.txt"
    shas.write_text("1\n\n", encoding="utf-8")
    assert notes_de.main(["x", str(data)]) == 0
    both = capsys.readouterr().out
    assert notes_de.main(["x", str(data), "--shas", str(shas)]) == 0
    only_first = capsys.readouterr().out
    assert "Behoben" in both and "Behoben" not in only_first


def test_release_notes_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = tmp_path / "prs.json"
    data.write_text("[]", encoding="utf-8")
    assert _run_script("tool/release/release_notes_de.py", [str(data)], monkeypatch) == 0


def test_changelog_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    body = tmp_path / "body.md"
    body.write_text("- Neu: eine Sache\n", encoding="utf-8")
    log = tmp_path / "CHANGELOG.md"
    log.write_text("# Changelog\n", encoding="utf-8")
    args = ["--version", "1.0.0", "--date", "2026-12-02", "--body-file", str(body), "--changelog", str(log)]
    assert _run_script("tool/release/changelog.py", args, monkeypatch) == 0
    assert "## [1.0.0]" in log.read_text(encoding="utf-8")


# check_native_lgpl


def test_native_lgpl_usage_and_bad_directory(capsys: pytest.CaptureFixture[str], tmp_path: Path) -> None:
    assert native_lgpl.main([]) == 2
    assert capsys.readouterr().out.strip()
    assert native_lgpl.main([str(tmp_path / "missing")]) == 2
    assert "not a directory" in capsys.readouterr().out


def test_native_lgpl_findings(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    library = tmp_path / "libmpv.so"
    library.write_bytes(
        b"Configuration: -Dgpl=true\nlibavcodec license: GPL version 2\n"
        b"--prefix=/x --enable-gpl\n"
    )
    assert native_lgpl.main([str(tmp_path)]) == 1
    out = capsys.readouterr().out
    assert "mpv built without -Dgpl=false" in out
    assert "libavcodec license is 'GPL version 2'" in out
    assert "--enable-gpl" in out


def test_native_lgpl_clean_and_missing(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    library = tmp_path / "libmpv.so"
    library.write_bytes(b"Configuration: -Dgpl=false\nlibavcodec license: LGPL version 2.1 or later\n")
    assert native_lgpl.main([str(tmp_path)]) == 0
    assert "OK: 1 libraries checked" in capsys.readouterr().out
    empty = tmp_path / "empty"
    empty.mkdir()
    assert native_lgpl.main([str(empty)]) == 1
    assert "no mpv build configuration" in capsys.readouterr().out


def test_native_lgpl_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    assert _run_script("tool/check_native_lgpl.py", [], monkeypatch) == 2


# check_fastlane_structure


def test_fastlane_main_prints_notes_and_problems(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(fastlane, "check", lambda _root: (["broken"], ["later"]))
    assert fastlane.main([str(tmp_path)]) == 1
    out = capsys.readouterr().out
    assert "pending: later" in out and "::error::broken" in out
    monkeypatch.setattr(fastlane, "check", lambda _root: ([], []))
    assert fastlane.main([str(tmp_path)]) == 0
    assert "fastlane structure OK." in capsys.readouterr().out


def test_fastlane_main_defaults_to_argv(monkeypatch: pytest.MonkeyPatch) -> None:
    seen: list[Path] = []
    monkeypatch.setattr(fastlane, "check", lambda root: (seen.append(root), ([], []))[1])
    monkeypatch.setattr(sys, "argv", ["x"])
    assert fastlane.main() == 0
    assert seen == [Path(".")]


def test_fastlane_entry_point(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    problems, _notes = fastlane.check(tmp_path)
    code = _run_script("tool/check_fastlane_structure.py", [str(tmp_path)], monkeypatch)
    assert code == (1 if problems else 0)


# remaining branches


def test_pr_meta_prints_every_finding(monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]) -> None:
    monkeypatch.setattr(pr_meta, "findings", lambda _title, _body: ["one", "two"])
    assert pr_meta.main() == 1
    assert capsys.readouterr().out == "::error::one\n::error::two\n"


def test_flathub_without_flutter_marker() -> None:
    with pytest.raises(flathub.ManifestError, match="flutter-version"):
        flathub.prepare("tag: v0 # release-tag\n", FVMRC, SHA)


def test_screenshot_mode_scan_path_skips_nested_directories(tmp_path: Path) -> None:
    (tmp_path / "sub").mkdir()
    (tmp_path / "sub" / "x.bin").write_bytes(b"Demotitel")
    errors = shot_mode.scan_path(tmp_path)
    assert len(errors) == 1 and errors[0].endswith("'Demotitel'")


def test_native_lgpl_other_lgpl_library_is_fine() -> None:
    problems, saw_mpv, saw_avcodec = native_lgpl.check_bytes(
        "x", b"libavformat license: LGPL version 2.1 or later\n"
    )
    assert problems == [] and not saw_mpv and not saw_avcodec


def test_apple_sdk_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    assert _run_script("tool/check_apple_sdk.py", ["--help"], monkeypatch) == 0


def test_pr_meta_note_after_other_lines() -> None:
    body = "Intro line\n<!-- hidden -->\n## Versionshinweis\nNeu: x.\n## Other\nignored\n"
    assert pr_meta.release_note(body) == "Neu: x."
    assert pr_meta.release_note("only intro\n") == ""
