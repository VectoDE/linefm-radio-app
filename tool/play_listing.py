#!/usr/bin/env python3
"""Uploads the Google Play store listing (texts and images) from fastlane/metadata/android.

The AAB upload (r0adkll/upload-google-play) only carries the release. The listing
itself (title, short and full description, icon, feature graphic, phone and tablet
screenshots) is sent here through the Android Publisher API, in one edit that is
validated or committed as a whole.

Usage (repository root):
  python3 -I tool/play_listing.py --check
      Offline check of the folder structure and the image sizes. No secret needed.
  python3 -I tool/play_listing.py --upload [--dry-run] [--package de.linefm.app]
      Needs the environment variable PLAY_SERVICE_ACCOUNT_JSON (service account
      key, never printed). With --dry-run the edit is validated and discarded,
      without it the edit is committed.

Folder layout per locale (names as in fastlane supply):
  title.txt, short_description.txt, full_description.txt
  images/icon.png                    512 x 512
  images/featureGraphic.png          1024 x 500
  images/phoneScreenshots/*.png      2 to 8 files
  images/sevenInchScreenshots/*.png  2 to 8 files (optional)
  images/tenInchScreenshots/*.png    2 to 8 files (optional)

Limits (https://support.google.com/googleplay/android-developer/answer/9866151):
  screenshots: PNG or JPEG, up to 8 MB, 320 to 3840 px per side, the long side at
  most twice the short side. Icon: 512 x 512, up to 1 MB. Feature graphic:
  1024 x 500, up to 15 MB.

Standard library plus the `openssl` command line tool (JWT signature).
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Protocol, cast

DEFAULT_PACKAGE = "de.linefm.app"
METADATA = Path("fastlane/metadata/android")
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
TOKEN_URI = "https://oauth2.googleapis.com/token"
API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
UPLOAD_API = (
    "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications"
)

TEXT_LIMITS = {"title.txt": 30, "short_description.txt": 80, "full_description.txt": 4000}
SCREENSHOT_TYPES = ("phoneScreenshots", "sevenInchScreenshots", "tenInchScreenshots")
MAX_SCREENSHOTS = 8
MIN_SCREENSHOTS = 2
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"


@dataclass
class Locale:
    """Listing of one language."""

    code: str
    title: str
    short_description: str
    full_description: str
    images: dict[str, list[Path]] = field(default_factory=lambda: {})


def png_size(path: Path) -> tuple[int, int]:
    """Reads width and height from the IHDR chunk of a PNG file."""
    with path.open("rb") as fh:
        head = fh.read(24)
    if len(head) < 24 or head[:8] != PNG_MAGIC or head[12:16] != b"IHDR":
        raise ValueError(f"{path}: not a PNG file")
    width, height = struct.unpack(">II", head[16:24])
    return int(width), int(height)


def _screenshot_problems(path: Path) -> list[str]:
    problems: list[str] = []
    try:
        width, height = png_size(path)
    except ValueError as exc:
        return [str(exc)]
    if path.stat().st_size > 8 * 1024 * 1024:
        problems.append(f"{path}: larger than 8 MB")
    short, long_ = min(width, height), max(width, height)
    if short < 320 or long_ > 3840:
        problems.append(f"{path}: {width}x{height} outside 320 to 3840 px")
    if long_ > 2 * short:
        problems.append(f"{path}: {width}x{height} is more than 2:1")
    return problems


def check_locale(root: Path, code: str) -> list[str]:
    """Structure and size problems of one locale folder."""
    base = root / METADATA / code
    problems: list[str] = []
    for name, limit in TEXT_LIMITS.items():
        file = base / name
        if not file.is_file():
            problems.append(f"{file}: missing")
            continue
        text = file.read_text(encoding="utf-8").strip()
        if not text:
            problems.append(f"{file}: empty")
        elif len(text) > limit:
            problems.append(f"{file}: {len(text)} characters, allowed {limit}")
    images = base / "images"
    for name, size, max_bytes in (
        ("icon.png", (512, 512), 1024 * 1024),
        ("featureGraphic.png", (1024, 500), 15 * 1024 * 1024),
    ):
        file = images / name
        if not file.is_file():
            problems.append(f"{file}: missing")
            continue
        try:
            actual = png_size(file)
        except ValueError as exc:
            problems.append(str(exc))
            continue
        if actual != size:
            problems.append(f"{file}: {actual[0]}x{actual[1]}, expected {size[0]}x{size[1]}")
        if file.stat().st_size > max_bytes:
            problems.append(f"{file}: larger than {max_bytes // 1024} KB")
    for kind in SCREENSHOT_TYPES:
        folder = images / kind
        files = sorted(folder.glob("*.png")) if folder.is_dir() else []
        if kind == "phoneScreenshots" or files:
            if not MIN_SCREENSHOTS <= len(files) <= MAX_SCREENSHOTS:
                problems.append(
                    f"{folder}: {len(files)} screenshots, required "
                    f"{MIN_SCREENSHOTS} to {MAX_SCREENSHOTS}"
                )
        for file in files:
            problems.extend(_screenshot_problems(file))
    return problems


def find_locales(root: Path) -> list[str]:
    """Locale folders below fastlane/metadata/android (those with a title)."""
    base = root / METADATA
    if not base.is_dir():
        return []
    return sorted(p.name for p in base.iterdir() if p.is_dir())


def load_locale(root: Path, code: str) -> Locale:
    """Reads texts and image paths of one locale (after check_locale passed)."""
    base = root / METADATA / code

    def read(name: str) -> str:
        return (base / name).read_text(encoding="utf-8").strip()

    loc = Locale(
        code=code,
        title=read("title.txt"),
        short_description=read("short_description.txt"),
        full_description=read("full_description.txt"),
    )
    images = base / "images"
    loc.images["icon"] = [images / "icon.png"]
    loc.images["featureGraphic"] = [images / "featureGraphic.png"]
    for kind in SCREENSHOT_TYPES:
        folder = images / kind
        if folder.is_dir():
            files = sorted(folder.glob("*.png"))
            if files:
                loc.images[kind] = files
    return loc


class Http(Protocol):
    """Transport for the API calls, replaced in the tests."""

    def request(
        self,
        method: str,
        url: str,
        *,
        headers: dict[str, str],
        body: bytes | None = None,
    ) -> dict[str, Any]: ...


def _https_opener() -> urllib.request.OpenerDirector:
    """An opener that only speaks https: every other scheme (file:, ftp:, http:) is refused."""
    opener = urllib.request.OpenerDirector()
    for handler in (
        urllib.request.UnknownHandler(),
        urllib.request.HTTPSHandler(),
        urllib.request.HTTPRedirectHandler(),
        urllib.request.HTTPDefaultErrorHandler(),
        urllib.request.HTTPErrorProcessor(),
    ):
        opener.add_handler(handler)
    return opener


class UrllibHttp:
    """Real transport. Error bodies are shortened and never contain the token."""

    def request(
        self,
        method: str,
        url: str,
        *,
        headers: dict[str, str],
        body: bytes | None = None,
    ) -> dict[str, Any]:
        if not url.startswith("https://"):
            raise RuntimeError("only https addresses are allowed")
        req = urllib.request.Request(url, data=body, method=method, headers=headers)  # noqa: S310
        try:
            with _https_opener().open(req, timeout=120) as resp:
                raw = resp.read()
        except urllib.error.HTTPError as exc:
            detail = exc.read()[:300].decode("utf-8", "replace")
            raise RuntimeError(f"{method} {url.split('?')[0]} -> {exc.code}: {detail}") from None
        return cast("dict[str, Any]", json.loads(raw)) if raw else {}


def _b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def sign_jwt(account: dict[str, str], now: int) -> str:
    """Builds the signed JWT for the token request (RS256 through openssl)."""
    head = _b64(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claims = _b64(
        json.dumps(
            {
                "iss": account["client_email"],
                "scope": SCOPE,
                "aud": TOKEN_URI,
                "iat": now,
                "exp": now + 3600,
            }
        ).encode()
    )
    signing_input = f"{head}.{claims}".encode("ascii")
    with tempfile.TemporaryDirectory() as tmp:
        key = Path(tmp) / "key.pem"
        fd = os.open(key, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "w", encoding="ascii") as fh:
            fh.write(account["private_key"])
        done = subprocess.run(  # noqa: S603
            ["openssl", "dgst", "-sha256", "-sign", str(key)],  # noqa: S607
            input=signing_input,
            capture_output=True,
            check=True,
        )
    return f"{head}.{claims}.{_b64(done.stdout)}"


def access_token(http: Http, account: dict[str, str], now: int) -> str:
    """Exchanges the service account key for an access token."""
    if account.get("token_uri", TOKEN_URI) != TOKEN_URI:
        raise RuntimeError("unexpected token_uri in the service account key")
    form = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": sign_jwt(account, now),
        }
    ).encode()
    reply = http.request(
        "POST",
        TOKEN_URI,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
        body=form,
    )
    return str(reply["access_token"])


class PlayListing:
    """One edit of the Play listing."""

    def __init__(self, http: Http, token: str, package: str) -> None:
        self.http = http
        self.package = package
        self.auth = {"Authorization": f"Bearer {token}"}
        self.edit = ""

    def _json(self, method: str, path: str, payload: dict[str, Any] | None = None) -> dict[str, Any]:
        headers = {**self.auth, "Content-Type": "application/json"}
        body = json.dumps(payload).encode() if payload is not None else None
        return self.http.request(method, f"{API}/{self.package}/{path}", headers=headers, body=body)

    def begin(self) -> None:
        self.edit = str(self._json("POST", "edits", {})["id"])

    def set_texts(self, loc: Locale) -> None:
        self._json(
            "PUT",
            f"edits/{self.edit}/listings/{loc.code}",
            {
                "language": loc.code,
                "title": loc.title,
                "shortDescription": loc.short_description,
                "fullDescription": loc.full_description,
            },
        )

    def replace_images(self, loc: Locale, kind: str, files: list[Path]) -> None:
        base = f"edits/{self.edit}/listings/{loc.code}/{kind}"
        self._json("DELETE", base)
        for file in files:
            self.http.request(
                "POST",
                f"{UPLOAD_API}/{self.package}/{base}?uploadType=media",
                headers={**self.auth, "Content-Type": "image/png"},
                body=file.read_bytes(),
            )

    def finish(self, dry_run: bool) -> None:
        if dry_run:
            self._json("POST", f"edits/{self.edit}:validate")
            self._json("DELETE", f"edits/{self.edit}")
        else:
            self._json("POST", f"edits/{self.edit}:commit")


def upload(root: Path, http: Http, account: dict[str, str], package: str, dry_run: bool) -> None:
    """Sends every locale as one edit."""
    codes = find_locales(root)
    problems = [p for code in codes for p in check_locale(root, code)]
    if not codes or problems:
        raise RuntimeError("listing check failed: " + "; ".join(problems or ["no locale found"]))
    play = PlayListing(http, access_token(http, account, int(time.time())), package)
    play.begin()
    for code in codes:
        loc = load_locale(root, code)
        play.set_texts(loc)
        for kind, files in loc.images.items():
            play.replace_images(loc, kind, files)
        print(f"{code}: texts and {sum(len(f) for f in loc.images.values())} images sent")
    play.finish(dry_run)
    print("edit validated and discarded" if dry_run else "edit committed")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").split("\n", maxsplit=1)[0])
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true", help="offline structure check")
    mode.add_argument("--upload", action="store_true", help="send the listing to Google Play")
    parser.add_argument("--dry-run", action="store_true", help="validate the edit, do not commit")
    parser.add_argument("--package", default=DEFAULT_PACKAGE)
    parser.add_argument("--root", default=".", help="repository root")
    args = parser.parse_args(argv)
    root = Path(cast("str", args.root))

    if args.check:
        codes = find_locales(root)
        problems = [p for code in codes for p in check_locale(root, code)]
        if not codes:
            problems.append(f"no locale folder below {METADATA}")
        for problem in problems:
            print(f"::error::{problem}", file=sys.stderr)
        if not problems:
            print(f"Play listing OK ({', '.join(codes)})")
        return 1 if problems else 0

    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "")
    if not raw:
        print("::error::PLAY_SERVICE_ACCOUNT_JSON is not set", file=sys.stderr)
        return 1
    try:
        account = cast("dict[str, str]", json.loads(raw))
        upload(
            root,
            UrllibHttp(),
            account,
            cast("str", args.package),
            cast("bool", args.dry_run),
        )
    except (RuntimeError, KeyError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"::error::Play listing upload failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
