"""Unit tests for tool/play_listing.py (standard library only, no network, no openssl).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path
from typing import Any
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("pl", ROOT / "tool/play_listing.py")
assert _spec is not None and _spec.loader is not None
pl = importlib.util.module_from_spec(_spec)
sys.modules["pl"] = pl  # dataclasses resolve their annotations through sys.modules
_spec.loader.exec_module(pl)


def png(width: int, height: int) -> bytes:
    """Smallest PNG with the given size (transparent pixels)."""

    def chunk(kind: bytes, data: bytes) -> bytes:
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    raw = (b"\x00" + b"\x00" * (width * 4)) * height
    return (
        pl.PNG_MAGIC
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


def make_locale(root: Path, code: str, phone: int = 2, tablet: int = 0) -> Path:
    base = root / pl.METADATA / code
    (base / "images" / "phoneScreenshots").mkdir(parents=True)
    (base / "title.txt").write_text("LINEFM\n", encoding="utf-8")
    (base / "short_description.txt").write_text("Short\n", encoding="utf-8")
    (base / "full_description.txt").write_text("Full text\n", encoding="utf-8")
    (base / "images" / "icon.png").write_bytes(png(512, 512))
    (base / "images" / "featureGraphic.png").write_bytes(png(1024, 500))
    for i in range(phone):
        (base / "images" / "phoneScreenshots" / f"{i}.png").write_bytes(png(360, 640))
    if tablet:
        folder = base / "images" / "tenInchScreenshots"
        folder.mkdir()
        for i in range(tablet):
            (folder / f"{i}.png").write_bytes(png(800, 1280))
    return base


class FakeHttp:
    def __init__(self) -> None:
        self.calls: list[tuple[str, str, bytes | None]] = []

    def request(
        self, method: str, url: str, *, headers: dict[str, str], body: bytes | None = None
    ) -> dict[str, Any]:
        self.calls.append((method, url, body))
        if "oauth2" in url:
            return {"access_token": "tok"}
        assert headers["Authorization"] == "Bearer tok"
        if url.endswith("/edits"):
            return {"id": "E1"}
        return {}


class RealRepoTest(unittest.TestCase):
    def test_listing_folders_are_complete(self) -> None:
        codes = pl.find_locales(ROOT)
        self.assertEqual(codes, ["de-DE", "en-US"])
        for code in codes:
            self.assertEqual(pl.check_locale(ROOT, code), [])

    def test_icon_is_512(self) -> None:
        for code in ("de-DE", "en-US"):
            size = pl.png_size(ROOT / pl.METADATA / code / "images" / "icon.png")
            self.assertEqual(size, (512, 512))


class CheckTest(unittest.TestCase):
    def test_valid_locale(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "de-DE", phone=3, tablet=2)
            self.assertEqual(pl.check_locale(Path(tmp), "de-DE"), [])

    def test_missing_icon_and_few_screenshots(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = make_locale(Path(tmp), "de-DE", phone=1)
            (base / "images" / "icon.png").unlink()
            text = "\n".join(pl.check_locale(Path(tmp), "de-DE"))
            self.assertIn("icon.png: missing", text)
            self.assertIn("1 screenshots, required 2 to 8", text)

    def test_wrong_sizes_and_limits(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = make_locale(Path(tmp), "en-US")
            (base / "images" / "featureGraphic.png").write_bytes(png(1000, 500))
            (base / "title.txt").write_text("x" * 31, encoding="utf-8")
            (base / "images" / "phoneScreenshots" / "0.png").write_bytes(png(300, 900))
            text = "\n".join(pl.check_locale(Path(tmp), "en-US"))
            self.assertIn("1000x500, expected 1024x500", text)
            self.assertIn("31 characters, allowed 30", text)
            self.assertIn("outside 320 to 3840 px", text)

    def test_tablet_folder_needs_two_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "en-US", tablet=1)
            text = "\n".join(pl.check_locale(Path(tmp), "en-US"))
            self.assertIn("tenInchScreenshots: 1 screenshots", text)

    def test_not_a_png(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = make_locale(Path(tmp), "en-US")
            (base / "images" / "icon.png").write_bytes(b"x" * 40)
            self.assertIn("not a PNG", "\n".join(pl.check_locale(Path(tmp), "en-US")))

    def test_main_check_exit_codes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch("sys.stderr"):
                self.assertEqual(pl.main(["--check", "--root", tmp]), 1)
            make_locale(Path(tmp), "de-DE")
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(pl.main(["--check", "--root", tmp]), 0)


class UploadTest(unittest.TestCase):
    ACCOUNT = {"client_email": "a@b.iam", "private_key": "k"}

    def _run(self, dry_run: bool) -> FakeHttp:
        http = FakeHttp()
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "de-DE", phone=2, tablet=2)
            with (
                mock.patch.object(pl, "sign_jwt", return_value="jwt"),
                contextlib.redirect_stdout(io.StringIO()),
            ):
                pl.upload(Path(tmp), http, self.ACCOUNT, "de.linefm.app", dry_run)
        return http

    def test_commit_flow(self) -> None:
        calls = self._run(False).calls
        steps = [(m, u.split("/applications/")[-1].split("?")[0]) for m, u, _ in calls[1:]]
        self.assertEqual(steps[0], ("POST", "de.linefm.app/edits"))
        self.assertIn(("PUT", "de.linefm.app/edits/E1/listings/de-DE"), steps)
        self.assertIn(
            ("DELETE", "de.linefm.app/edits/E1/listings/de-DE/phoneScreenshots"), steps
        )
        uploads = [u for m, u, _ in calls if m == "POST" and "uploadType=media" in u]
        self.assertEqual(len(uploads), 1 + 1 + 2 + 2)
        self.assertEqual(steps[-1], ("POST", "de.linefm.app/edits/E1:commit"))

    def test_dry_run_validates_and_discards(self) -> None:
        steps = [(m, u.rsplit("/", 1)[-1]) for m, u, _ in self._run(True).calls]
        self.assertIn(("POST", "E1:validate"), steps)
        self.assertEqual(steps[-1], ("DELETE", "E1"))
        self.assertNotIn(("POST", "E1:commit"), steps)

    def test_text_payload(self) -> None:
        put = next(b for m, _, b in self._run(False).calls if m == "PUT")
        self.assertEqual(json.loads(put or b"")["title"], "LINEFM")

    def test_broken_listing_stops_before_any_call(self) -> None:
        http = FakeHttp()
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "de-DE", phone=0)
            with self.assertRaises(RuntimeError):
                pl.upload(Path(tmp), http, self.ACCOUNT, "de.linefm.app", False)
        self.assertEqual(http.calls, [])

    def test_foreign_token_uri_is_rejected(self) -> None:
        foreign = {**self.ACCOUNT, "token_uri": "https://evil.example/t"}
        with self.assertRaises(RuntimeError):
            pl.access_token(FakeHttp(), foreign, 0)

    def test_main_needs_secret(self) -> None:
        with mock.patch.dict("os.environ", {}, clear=True), mock.patch("sys.stderr"):
            self.assertEqual(pl.main(["--upload"]), 1)


if __name__ == "__main__":
    unittest.main()
