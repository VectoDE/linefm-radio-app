"""Coverage tests for tool/check_social_images.py on a synthetic repository."""

from __future__ import annotations

import importlib.util
import json
import runpy
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_social_images.py"
_spec = importlib.util.spec_from_file_location("csi_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
csi = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(csi)

BASE = "https://example.org"
SPEC = {
    "baseUrl": BASE,
    "outDir": "web/social",
    "platforms": "Android and iOS",
    "claim": {"de": "Radio", "en": "Radio"},
    "sizes": {"og": {"width": 12, "height": 6}, "twitter": {"width": 12, "height": 5}},
    "pages": [{"key": "p", "html": {"de": "web/de.html"}, "label": None}],
}


def _png(width: int, height: int) -> bytes:
    return (
        csi.PNG_SIGNATURE + b"\x00\x00\x00\rIHDR"
        + width.to_bytes(4, "big") + height.to_bytes(4, "big") + b"\x00" * 8
    )


def _page(extra_head: str = "", alt: bool = True) -> str:
    og = f"{BASE}/social/og-p-de.png"
    tw = f"{BASE}/social/twitter-p-de.png"
    alts = (
        '<meta property="og:image:alt" content="a"><meta name="twitter:image:alt" content="b">'
        if alt
        else ""
    )
    return (
        "<html><head>"
        f'<meta property="og:image" content="{og}">'
        '<meta property="og:image:type" content="image/png">'
        '<meta property="og:image:width" content="12">'
        '<meta property="og:image:height" content="6">'
        '<meta name="twitter:card" content="summary_large_image">'
        f'<meta name="twitter:image" content="{tw}">'
        f"{alts}{extra_head}</head></html>"
    )


def _world(tmp_path: Path, html: str, images: dict[str, bytes] | None = None,
           spec: dict | None = None) -> Path:
    (tmp_path / "tool" / "media").mkdir(parents=True)
    (tmp_path / "tool/media/social_images.json").write_text(
        json.dumps(spec or SPEC), encoding="utf-8"
    )
    (tmp_path / "web").mkdir()
    (tmp_path / "web/de.html").write_text(html, encoding="utf-8")
    if images is not None:
        folder = tmp_path / "web" / "social"
        folder.mkdir()
        for name, data in images.items():
            (folder / name).write_bytes(data)
    return tmp_path


GOOD_IMAGES = {"og-p-de.png": _png(12, 6), "twitter-p-de.png": _png(12, 5)}


def test_consistent_repository(tmp_path: Path) -> None:
    assert csi.findings(_world(tmp_path, _page(), dict(GOOD_IMAGES))) == []


def test_blank_json_ld_block_is_ignored(tmp_path: Path) -> None:
    head = '<script type="application/ld+json">  </script>'
    assert csi.findings(_world(tmp_path, _page(head), dict(GOOD_IMAGES))) == []


def test_json_ld_image_mismatch(tmp_path: Path) -> None:
    ld = json.dumps({"a": [{"image": f"{BASE}/social/other.png"}]})
    head = f'<script type="application/ld+json">{ld}</script>'
    found = csi.findings(_world(tmp_path, _page(head), dict(GOOD_IMAGES)))
    assert len(found) == 1 and "differs from og:image" in found[0]


def test_missing_alt_text(tmp_path: Path) -> None:
    found = csi.findings(_world(tmp_path, _page(alt=False), dict(GOOD_IMAGES)))
    assert [f.rsplit(": ", 1)[-1] for f in found] == ["og:image:alt missing", "twitter:image:alt missing"]


def test_image_folder_problems(tmp_path: Path) -> None:
    images = {"og-p-de.png": _png(1, 1), "stray.png": _png(1, 1)}
    found = csi.findings(_world(tmp_path, _page(), images))
    text = "\n".join(found)
    assert "web/social/twitter-p-de.png: missing" in text
    assert "web/social/stray.png: not in tool/media/social_images.json" in text
    assert "web/social/og-p-de.png: size (1, 1), expected (12, 6)" in text


def test_missing_image_folder(tmp_path: Path) -> None:
    found = csi.findings(_world(tmp_path, _page(), None))
    assert sum("missing (run" in f for f in found) == 2


def test_version_text_and_hreflang(tmp_path: Path) -> None:
    spec = json.loads(json.dumps(SPEC))
    spec["claim"] = {"de": "Version 1.2.3"}
    spec["pages"][0]["html"] = {"de": "web/de.html", "en": "web/de.html"}
    root = _world(tmp_path, _page(), dict(GOOD_IMAGES), spec)
    found = csi.findings(root)
    assert any(f.startswith("version-like text on an image") for f in found)
    assert any("hreflang en missing" in f for f in found)


def test_main_consistent_and_failing(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(csi, "findings", lambda: [])
    assert csi.main() == 0
    assert "consistent" in capsys.readouterr().out
    monkeypatch.setattr(csi, "findings", lambda: ["one", "two"])
    assert csi.main() == 1
    out = capsys.readouterr().out
    assert "one\ntwo" in out and "2 finding(s)" in out


def test_script_entry_point() -> None:
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 0
