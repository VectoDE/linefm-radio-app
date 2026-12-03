"""Unit tests for tool/play_listing.py (standard library only, no network, no openssl).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import runpy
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


class CheckLocaleDetailsTest(unittest.TestCase):
    def locale(self, **kwargs: int) -> tuple[Path, Path, "tempfile.TemporaryDirectory[str]"]:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        base = make_locale(Path(tmp.name), "en-US", **kwargs)
        return Path(tmp.name), base, tmp

    def problems(self, root: Path) -> str:
        return "\n".join(pl.check_locale(root, "en-US"))

    def test_missing_and_empty_texts(self) -> None:
        root, base, _ = self.locale()
        (base / "title.txt").unlink()
        (base / "short_description.txt").write_text("  \n", encoding="utf-8")
        text = self.problems(root)
        self.assertIn("title.txt: missing", text)
        self.assertIn("short_description.txt: empty", text)

    def test_missing_feature_graphic(self) -> None:
        root, base, _ = self.locale()
        (base / "images" / "featureGraphic.png").unlink()
        self.assertIn("featureGraphic.png: missing", self.problems(root))

    def test_oversized_icon_is_reported(self) -> None:
        root, base, _ = self.locale()
        with (base / "images" / "icon.png").open("ab") as fh:
            fh.write(b"\0" * (1024 * 1024 + 1))
        self.assertIn("icon.png: larger than 1024 KB", self.problems(root))

    def test_screenshot_that_is_not_a_png(self) -> None:
        root, base, _ = self.locale()
        (base / "images" / "phoneScreenshots" / "0.png").write_bytes(b"junk")
        self.assertIn("0.png: not a PNG file", self.problems(root))

    def test_oversized_screenshot_is_reported(self) -> None:
        root, base, _ = self.locale()
        with (base / "images" / "phoneScreenshots" / "0.png").open("ab") as fh:
            fh.write(b"\0" * (8 * 1024 * 1024 + 1))
        self.assertIn("0.png: larger than 8 MB", self.problems(root))

    def test_screenshot_wider_than_two_to_one(self) -> None:
        root, base, _ = self.locale()
        (base / "images" / "phoneScreenshots" / "0.png").write_bytes(png(400, 1000))
        self.assertIn("400x1000 is more than 2:1", self.problems(root))

    def test_too_many_screenshots(self) -> None:
        root, _, _ = self.locale(phone=9)
        self.assertIn("9 screenshots, required 2 to 8", self.problems(root))

    def test_no_phone_folder_at_all(self) -> None:
        root, base, _ = self.locale(phone=0)
        (base / "images" / "phoneScreenshots").rmdir()
        self.assertIn("0 screenshots, required 2 to 8", self.problems(root))


class LocaleLoadingTest(unittest.TestCase):
    def test_find_locales_without_metadata_folder(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(pl.find_locales(Path(tmp)), [])

    def test_find_locales_ignores_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "de-DE")
            (Path(tmp) / pl.METADATA / "README.md").write_text("x", encoding="utf-8")
            self.assertEqual(pl.find_locales(Path(tmp)), ["de-DE"])

    def test_load_locale_collects_texts_and_images(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = make_locale(Path(tmp), "de-DE", phone=3, tablet=2)
            (base / "images" / "sevenInchScreenshots").mkdir()
            loc = pl.load_locale(Path(tmp), "de-DE")
        self.assertEqual((loc.code, loc.title), ("de-DE", "LINEFM"))
        self.assertEqual((loc.short_description, loc.full_description), ("Short", "Full text"))
        self.assertEqual(sorted(loc.images), ["featureGraphic", "icon", "phoneScreenshots", "tenInchScreenshots"])
        self.assertEqual([p.name for p in loc.images["phoneScreenshots"]], ["0.png", "1.png", "2.png"])


class _Resp(io.BytesIO):
    def __enter__(self) -> "_Resp":
        return self

    def __exit__(self, *_exc: object) -> None:
        self.close()


class UrllibHttpTest(unittest.TestCase):
    def test_opener_has_no_plain_http_or_file_handler(self) -> None:
        for url in ("http://x.test/", "file:///etc/passwd"):
            with self.assertRaises(pl.urllib.error.URLError):
                pl._https_opener().open(url, timeout=1)

    def test_non_https_address_is_refused(self) -> None:
        with self.assertRaises(RuntimeError):
            pl.UrllibHttp().request("GET", "http://x.test/", headers={})

    def test_json_body_is_parsed(self) -> None:
        opener = mock.Mock()
        opener.open.return_value = _Resp(b'{"id": "E1"}')
        with mock.patch.object(pl, "_https_opener", return_value=opener):
            reply = pl.UrllibHttp().request("POST", "https://x.test/a", headers={"A": "b"}, body=b"{}")
        self.assertEqual(reply, {"id": "E1"})
        request = opener.open.call_args.args[0]
        self.assertEqual((request.get_method(), request.data), ("POST", b"{}"))

    def test_empty_body_gives_empty_dict(self) -> None:
        opener = mock.Mock()
        opener.open.return_value = _Resp(b"")
        with mock.patch.object(pl, "_https_opener", return_value=opener):
            self.assertEqual(pl.UrllibHttp().request("DELETE", "https://x.test/a", headers={}), {})

    def test_http_error_is_shortened_and_hides_query(self) -> None:
        error = pl.urllib.error.HTTPError("https://x.test/a?token=secret", 403, "no", None, io.BytesIO(b"x" * 500))  # type: ignore[arg-type]
        opener = mock.Mock()
        opener.open.side_effect = error
        with mock.patch.object(pl, "_https_opener", return_value=opener):
            with self.assertRaises(RuntimeError) as raised:
                pl.UrllibHttp().request("GET", "https://x.test/a?token=secret", headers={})
        message = str(raised.exception)
        self.assertTrue(message.startswith("GET https://x.test/a -> 403: "))
        self.assertNotIn("secret", message)
        self.assertEqual(len(message.split(": ", 1)[1]), 300)


class JwtTest(unittest.TestCase):
    ACCOUNT = {"client_email": "a@b.iam", "private_key": "PRIVATE-KEY"}

    def test_sign_jwt_builds_three_parts_and_signs_with_openssl(self) -> None:
        seen: dict[str, Any] = {}

        def fake_run(cmd: list[str], **kwargs: Any) -> Any:
            seen["cmd"], seen["input"] = cmd, kwargs["input"]
            seen["key"] = Path(cmd[-1]).read_text(encoding="ascii")
            return mock.Mock(stdout=b"\xfb\xff\xfe")

        with mock.patch.object(pl.subprocess, "run", side_effect=fake_run):
            token = pl.sign_jwt(self.ACCOUNT, 1000)
        head, claims, signature = token.split(".")
        self.assertEqual(json.loads(pl.base64.urlsafe_b64decode(head + "==")), {"alg": "RS256", "typ": "JWT"})
        body = json.loads(pl.base64.urlsafe_b64decode(claims + "=="))
        self.assertEqual((body["iss"], body["iat"], body["exp"]), ("a@b.iam", 1000, 4600))
        self.assertEqual((body["scope"], body["aud"]), (pl.SCOPE, pl.TOKEN_URI))
        self.assertEqual(signature, "-__-")
        self.assertEqual(seen["cmd"][:4], ["openssl", "dgst", "-sha256", "-sign"])
        self.assertEqual(seen["input"], f"{head}.{claims}".encode("ascii"))
        self.assertEqual(seen["key"], "PRIVATE-KEY")

    def test_access_token_exchanges_the_signed_assertion(self) -> None:
        http = FakeHttp()
        with mock.patch.object(pl, "sign_jwt", return_value="jwt"):
            token = pl.access_token(http, self.ACCOUNT, 5)
        self.assertEqual(token, "tok")
        method, url, body = http.calls[0]
        self.assertEqual((method, url), ("POST", pl.TOKEN_URI))
        self.assertIn(b"assertion=jwt", body or b"")

    def test_explicit_default_token_uri_is_accepted(self) -> None:
        http = FakeHttp()
        with mock.patch.object(pl, "sign_jwt", return_value="jwt"):
            self.assertEqual(pl.access_token(http, {**self.ACCOUNT, "token_uri": pl.TOKEN_URI}, 5), "tok")


class UploadErrorsTest(unittest.TestCase):
    def test_no_locale_is_reported(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(RuntimeError) as raised:
                pl.upload(Path(tmp), FakeHttp(), {}, "p", False)
        self.assertIn("no locale found", str(raised.exception))


class MainUploadTest(unittest.TestCase):
    ENV = {"PLAY_SERVICE_ACCOUNT_JSON": '{"client_email": "a"}'}

    def run_main(self, argv: list[str], env: dict[str, str]) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.dict("os.environ", env, clear=True), \
                contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            return pl.main(argv), out.getvalue(), err.getvalue()

    def test_upload_passes_options_to_upload(self) -> None:
        with mock.patch.object(pl, "upload") as upload:
            code, _, _ = self.run_main(["--upload", "--dry-run", "--package", "x.y", "--root", "r"], self.ENV)
        self.assertEqual(code, 0)
        root, http, account, package, dry_run = upload.call_args.args
        self.assertEqual((root, package, dry_run, account), (Path("r"), "x.y", True, {"client_email": "a"}))
        self.assertIsInstance(http, pl.UrllibHttp)

    def test_upload_defaults(self) -> None:
        with mock.patch.object(pl, "upload") as upload:
            self.run_main(["--upload"], self.ENV)
        self.assertEqual(upload.call_args.args[3:], (pl.DEFAULT_PACKAGE, False))

    def test_expected_failures_are_reported_as_errors(self) -> None:
        for error in (RuntimeError("boom"), KeyError("k"), ValueError("v"),
                      pl.subprocess.CalledProcessError(1, "openssl")):
            with mock.patch.object(pl, "upload", side_effect=error):
                code, _, err = self.run_main(["--upload"], self.ENV)
            self.assertEqual(code, 1)
            self.assertIn(f"::error::Play listing upload failed: {type(error).__name__}", err)

    def test_invalid_json_secret_is_an_error(self) -> None:
        code, _, err = self.run_main(["--upload"], {"PLAY_SERVICE_ACCOUNT_JSON": "{nope"})
        self.assertEqual(code, 1)
        self.assertIn("JSONDecodeError", err)

    def test_check_without_locale_folder_reports_it(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            code, _, err = self.run_main(["--check", "--root", tmp], {})
        self.assertEqual(code, 1)
        self.assertIn(f"no locale folder below {pl.METADATA}", err)

    def test_check_success_lists_locales(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            make_locale(Path(tmp), "de-DE")
            make_locale(Path(tmp), "en-US")
            code, out, _ = self.run_main(["--check", "--root", tmp], {})
        self.assertEqual((code, out.strip()), (0, "Play listing OK (de-DE, en-US)"))

    def test_script_entry_point_exits_with_main_status(self) -> None:
        with mock.patch.object(sys, "argv", ["play_listing.py", "--check", "--root", str(ROOT)]), \
                contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(ROOT / "tool/play_listing.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
