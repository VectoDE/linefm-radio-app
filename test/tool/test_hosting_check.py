#!/usr/bin/env python3
"""Tests for tool/hosting_check.py: the repository configs pass, and each kind of drift is caught."""

import contextlib
import http.server
import importlib.util
import io
import runpy
import shutil
import sys
import tempfile
import threading
import types
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
_SPEC = importlib.util.spec_from_file_location("hosting_check", REPO / "tool" / "hosting_check.py")
assert _SPEC is not None and _SPEC.loader is not None
hosting_check = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(hosting_check)


class ConsistencyTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        shutil.copytree(REPO / "deploy", self.tmp / "deploy")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def edit(self, rel: str, old: str, new: str) -> None:
        path = self.tmp / "deploy" / rel
        text = path.read_text(encoding="utf-8")
        self.assertIn(old, text)
        path.write_text(text.replace(old, new, 1), encoding="utf-8")

    def test_repository_is_consistent(self):
        self.assertEqual(hosting_check.consistency(REPO), [])

    def test_missing_legacy_redirect_in_cloudflare_is_found(self):
        self.edit("cloudflare/_redirects", "/lizenz /license/ 301", "")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("Cloudflare _redirects" in e and "/lizenz" in e for e in errors), errors)

    def test_missing_legacy_redirect_in_htaccess_is_found(self):
        self.edit("plesk/.htaccess", "RewriteRule ^barrierefreiheit(?:/(.*))?$ /accessibility/$1 [R=301,L]", "")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any(".htaccess" in e and "barrierefreiheit" in e for e in errors), errors)

    def test_missing_legacy_redirect_in_nginx_is_found(self):
        self.edit("nginx/snippets/linefm-locations.conf", "return 301 /license/$1$is_args$args;", "return 404;")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("nginx locations" in e and "/lizenz" in e for e in errors), errors)

    def test_netlify_and_vercel_redirects_are_present(self):
        self.assertEqual(hosting_check.redirect_errors(REPO), [])

    def test_csp_drift_in_cloudflare_is_found(self):
        self.edit("cloudflare/_headers", "frame-ancestors 'none'", "frame-ancestors 'self'")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("content-security-policy" in e and "Cloudflare" in e for e in errors), errors)

    def test_missing_header_in_htaccess_is_found(self):
        self.edit("plesk/.htaccess", 'Header always set X-Frame-Options "DENY"', "")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("x-frame-options" in e for e in errors), errors)

    def test_cache_drift_in_plesk_nginx_is_found(self):
        self.edit("plesk/nginx-additional.conf", "max-age=31536000, immutable", "max-age=3600")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("Plesk nginx" in e for e in errors), errors)

    def test_cache_drift_in_htaccess_probe_is_found(self):
        self.edit("plesk/.htaccess", 'm#^/canvaskit/#">\n        Header always set Cache-Control "public, max-age=31536000, immutable"',
                  'm#^/canvaskit/#">\n        Header always set Cache-Control "no-cache"')
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("/canvaskit/" in e and ".htaccess" in e for e in errors), errors)


    def test_missing_nginx_headers_are_found(self):
        (self.tmp / "deploy/nginx/snippets/linefm-headers.conf").write_text("# nothing\n", encoding="utf-8")
        errors = hosting_check.consistency(self.tmp)
        self.assertIn("nginx snippet: no add_header found", errors)

    def test_weak_csp_is_found(self):
        path = self.tmp / "deploy/nginx/snippets/linefm-headers.conf"
        text = path.read_text(encoding="utf-8")
        path.write_text(text.replace("object-src 'none'", "object-src 'self'"), encoding="utf-8")
        errors = hosting_check.consistency(self.tmp)
        self.assertIn("CSP lacks 'object-src 'none''", errors)

    def test_cache_value_set_difference_is_found(self):
        self.edit("cloudflare/_headers", "max-age=3600", "max-age=7200")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("Cache-Control values in Cloudflare _headers differ" in e for e in errors), errors)

    def test_cloudflare_path_without_a_cache_rule_is_found(self):
        path = self.tmp / "deploy/cloudflare/_headers"
        lines = path.read_text(encoding="utf-8").splitlines()
        # Drop the rule block that matches /robots.txt.
        kept, skip = [], False
        for line in lines:
            if line.strip() == "/robots.txt":
                skip = True
                continue
            if skip and line[:1].isspace():
                continue
            skip = False
            kept.append(line)
        path.write_text("\n".join(kept) + "\n", encoding="utf-8")
        errors = hosting_check.consistency(self.tmp)
        self.assertTrue(any("/robots.txt matches 0 Cache-Control rules" in e for e in errors), errors)

    def test_netlify_and_vercel_rules_are_checked_when_present(self):
        (self.tmp / "netlify.toml").write_text("# no redirects\n", encoding="utf-8")
        (self.tmp / "vercel.json").write_text("{}\n", encoding="utf-8")
        errors = hosting_check.redirect_errors(self.tmp)
        self.assertTrue(any(e.startswith("netlify.toml: missing 301 redirect /impressum") for e in errors), errors)
        self.assertTrue(any(e.startswith("vercel.json: missing 301 redirect /lizenz") for e in errors), errors)


class ParserTest(unittest.TestCase):
    def test_nginx_headers_lowercases_names(self):
        text = 'add_header X-Frame-Options "DENY" always;\n  add_header Cache-Control "no-cache" always;\nfoo;\n'
        self.assertEqual(hosting_check.nginx_headers(text),
                         {"x-frame-options": "DENY", "cache-control": "no-cache"})

    def test_htaccess_rules_split_contexts(self):
        text = "\n".join([
            'Header always set X-Frame-Options "DENY"',
            'Header always set Cache-Control "no-cache"',
            '<FilesMatch "\\.png$">',
            '    Header always set Cache-Control "png"',
            "</FilesMatch>",
            '<If "%{REQUEST_URI} =~ m#^/a/# || %{REQUEST_URI} =~ m#^/b/#">',
            '    Header always set Cache-Control "dir"',
            "</If>",
            "# comment",
        ])
        headers, rules = hosting_check.htaccess_rules(text)
        self.assertEqual(headers, {"x-frame-options": "DENY"})
        self.assertEqual([(k, v) for k, _, v in rules], [("top", "no-cache"), ("file", "png"), ("if", "dir")])
        self.assertEqual(hosting_check.htaccess_cache(rules, "/index.html"), "no-cache")
        self.assertEqual(hosting_check.htaccess_cache(rules, "/x/logo.png"), "png")
        self.assertEqual(hosting_check.htaccess_cache(rules, "/b/logo.png"), "dir")
        self.assertEqual(hosting_check.htaccess_cache(rules, "/a/x.txt"), "dir")
        self.assertIsNone(hosting_check.htaccess_cache([], "/x"))

    def test_plesk_cache_default_and_overrides(self):
        text = ('set $linefm_cache "no-cache";\n'
                'if ($uri ~ "^/assets/") {\n    set $linefm_cache "assets";\n}\n'
                'if ($uri ~ "\\.js$") {\n    set $linefm_cache "js";\n}\n')
        self.assertEqual(hosting_check.plesk_cache(text, "/"), "no-cache")
        self.assertEqual(hosting_check.plesk_cache(text, "/assets/a.png"), "assets")
        self.assertEqual(hosting_check.plesk_cache(text, "/assets/a.js"), "js")
        self.assertIsNone(hosting_check.plesk_cache("# nothing", "/"))

    def test_cloudflare_headers_blocks(self):
        text = "\n".join([
            "  stray: ignored",
            "# comment",
            "",
            "/*",
            "  X-Frame-Options: DENY",
            "  ! Server",
            "/assets/*",
            "  Cache-Control: public, max-age=1",
            "/robots.txt",
            "  Cache-Control: no-cache",
        ])
        star, caches = hosting_check.cloudflare_headers(text)
        self.assertEqual(star, {"x-frame-options": "DENY"})
        self.assertEqual(caches, [("/assets/*", "public, max-age=1"), ("/robots.txt", "no-cache")])
        self.assertEqual(hosting_check.cloudflare_cache(caches, "/assets/a/b.png"), ["public, max-age=1"])
        self.assertEqual(hosting_check.cloudflare_cache(caches, "/robots.txt"), ["no-cache"])
        self.assertEqual(hosting_check.cloudflare_cache(caches, "/other"), [])


class _Sock(io.BytesIO):
    def __init__(self, reply: bytes) -> None:
        super().__init__(reply)
        self.sent = b""

    def sendall(self, data: bytes) -> None:
        self.sent += data

    def makefile(self, mode: str = "rb", *_a: object, **_k: object) -> io.BytesIO:
        return io.BytesIO(self.getvalue())

    def __enter__(self) -> "_Sock":
        return self

    def __exit__(self, *_exc: object) -> None:
        return None


class _Context:
    def __init__(self, tls: _Sock) -> None:
        self.tls = tls
        self.server_hostname = ""

    def wrap_socket(self, raw: object, server_hostname: str) -> _Sock:
        self.server_hostname = server_hostname
        return self.tls


class _Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self) -> None:  # noqa: N802
        body = b"hello"
        self.send_response(200)
        self.send_header("X-Host", self.headers.get("Host", ""))
        self.send_header("X-Enc", self.headers.get("Accept-Encoding", ""))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_HEAD(self) -> None:  # noqa: N802
        self.send_response(204)
        self.end_headers()

    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return None


class ClientTest(unittest.TestCase):
    def test_plain_get_sends_virtual_host_and_returns_parts(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        client = hosting_check.Client("127.0.0.1", server.server_address[1], False, "app.test")
        status, headers, body = client.get("/x", {"Accept-Encoding": "gzip"})
        self.assertEqual((status, body), (200, b"hello"))
        self.assertEqual(hosting_check.hget(headers, "x-host"), "app.test")
        self.assertEqual(hosting_check.hget(headers, "X-Enc"), "gzip")
        status, _, body = client.get("/x", method="HEAD")
        self.assertEqual((status, body), (204, b""))

    def test_tls_request_uses_sni_and_parses_the_response(self):
        reply = b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nX-A: 1\r\n\r\nok"
        tls = _Sock(reply)
        ctx = _Context(tls)
        with mock.patch.object(hosting_check.ssl, "create_default_context", return_value=ctx) as create, \
                mock.patch.object(hosting_check.socket, "create_connection", return_value=_Sock(b"")) as conn:
            client = hosting_check.Client("127.0.0.1", 8443, True, "app.test", "ca.pem")
            status, headers, body = client.get("/p", {"X-T": "v"})
        create.assert_called_once_with(cafile="ca.pem")
        conn.assert_called_once_with(("127.0.0.1", 8443), timeout=20)
        self.assertEqual((status, body, ctx.server_hostname), (200, b"ok", "app.test"))
        self.assertEqual(hosting_check.hget(headers, "x-a"), "1")
        self.assertTrue(tls.sent.startswith(b"GET /p HTTP/1.1\r\nConnection: close\r\n"))
        self.assertIn(b"Host: app.test\r\n", tls.sent)
        self.assertIn(b"X-T: v\r\n", tls.sent)

    def test_header_helpers(self):
        headers = [("Cache-Control", "a"), ("cache-control", "b"), ("ETag", "e")]
        self.assertEqual(hosting_check.hget(headers, "CACHE-CONTROL"), "a")
        self.assertIsNone(hosting_check.hget(headers, "Vary"))
        self.assertEqual(hosting_check.hcount(headers, "cache-control"), 2)
        self.assertEqual(hosting_check.hcount(headers, "Vary"), 0)


SEC_HEADERS = 'add_header X-Frame-Options "DENY" always;\nadd_header X-Content-Type-Options "nosniff" always;\n'
NO_CACHE = hosting_check.NO_CACHE


class FakeServer:
    """Answers like a correct server for a throw-away build folder; `faults` switch single behaviours off."""

    def __init__(self, web: Path, faults: set[str] | None = None, redirect: bool = False) -> None:
        self.web = web
        self.faults = faults or set()
        self.calls: list[tuple[str, dict[str, str] | None, str]] = []
        self.index = b"<html>index</html>"
        self.expected = {}
        concrete = {
            "/main.0123abcd.dart.wasm": "/main.1.dart.wasm",
            "/main.0123abcd.dart.js": "/main.1.dart.js",
            "/main.0123abcd.dart.mjs": "/main.1.dart.mjs",
            "/canvaskit/abcdef/skwasm.wasm": "/canvaskit/v1/skwasm.wasm",
            "/assets/fonts/fallback/notosans/v39/abcd.woff2": "/assets/fonts/fallback/noto/a.woff2",
        }
        for sample, value in hosting_check.PROBES:
            self.expected[concrete.get(sample, sample)] = value
        self.redirect = redirect

    def client(self, *_args: object, **_kwargs: object) -> "FakeServer":
        return self

    def sec(self) -> list[tuple[str, str]]:
        if "sec" in self.faults:
            return [("X-Frame-Options", "SAMEORIGIN")]
        out = [("X-Frame-Options", "DENY"), ("X-Content-Type-Options", "nosniff")]
        if "dup" in self.faults:
            out.append(("X-Frame-Options", "DENY"))
        if "cors" in self.faults:
            out.append(("Access-Control-Allow-Origin", "*"))
        out.append(("Server", "nginx/1.25" if "version" in self.faults else "nginx"))
        return out

    def get(self, path: str, headers: dict[str, str] | None = None, method: str = "GET"):
        self.calls.append((path, headers, method))
        h = self.sec()
        if path == "/healthz":
            return (200, h, b"ok") if "health" not in self.faults else (503, h, b"down")
        if path in ("/_headers", "/_redirects", "/.htaccess", "/.git/config", "/.env"):
            if "leak" in self.faults:
                return 200, h, b"Content-Security-Policy"
            return (404 if "403" not in self.faults else 403), h, b""
        old = {"/impressum/": "/legal-notice/", "/datenschutz/en/": "/privacy/en/", "/impressum": "/legal-notice/",
               "/lizenz/": "/license/", "/lizenz/en/": "/license/en/", "/lizenz": "/license/",
               "/barrierefreiheit/": "/accessibility/", "/barrierefreiheit/en/": "/accessibility/en/",
               "/barrierefreiheit": "/accessibility/"}
        if path in old:
            if "redirect" in self.faults:
                return 302, h, b""
            return 301, h + [("Location", "https://app.test" + old[path])], b""
        if path.startswith("/legal-notice/gibtsnicht"):
            return (200 if "legal404" in self.faults else 404), h, b""
        if path in ("/legal-notice/", "/legal-notice/index.html", "/privacy/", "/license/", "/support/", "/support/en/"):
            if "legal" in self.faults and path == "/privacy/":
                return 500, h, b""
            return 200, h + [("Cache-Control", NO_CACHE), ("ETag", '"e"')], b"legal"
        if path in ("/gibtsnicht.js", "/assets/gibtsnicht.png", "/main.00000000.dart.wasm"):
            return (200 if "notfound" in self.faults else 404), h, b""
        if path in ("/radio/favoriten", "/einstellungen/sprache", "/some/deep/link"):
            if "spa" in self.faults:
                return 404, h, b"other"
            cache = "x" if "spa_cache" in self.faults else NO_CACHE
            if "spa_body" in self.faults and path == "/some/deep/link":
                return 200, h + [("Cache-Control", cache)], b"different"
            return 200, h + [("Cache-Control", cache)], self.index
        if path in self.expected or path == "/":
            h = list(h)
            cache = self.expected.get(path, NO_CACHE)
            if "cache" in self.faults and path == "/robots.txt":
                cache = "wrong"
            h.append(("Cache-Control", cache))
            if "etag" not in self.faults:
                h.append(("ETag", '"e"'))
            if headers and "If-None-Match" in headers and "etag" not in self.faults:
                if "304" in self.faults:
                    return 200, h, b"body"
                if "304body" in self.faults:
                    return 304, h, b"body"
                if "304cache" in self.faults:
                    return 304, [x for x in h if x[0] != "Cache-Control"], b""
                return 304, h, b""
            if headers and headers.get("Accept-Encoding") == "gzip":
                if "gzip" not in self.faults and not ("notices" in self.faults and path == "/assets/NOTICES"):
                    h.append(("Content-Encoding", "gzip"))
                if "vary" not in self.faults:
                    h.append(("Vary", "Accept-Encoding"))
            ctype = ("application/wasm" if path.endswith(".wasm") else
                     "text/javascript" if path.endswith((".mjs", ".js")) else
                     "application/manifest+json" if path.endswith(".webmanifest") else
                     "application/json" if "well-known" in path else
                     "text/html")
            if "ctype" in self.faults and path.endswith(".wasm"):
                ctype = "text/plain"
            h.append(("Content-Type", ctype))
            status = 200 if "status" not in self.faults or path != "/robots.txt" else 500
            body = self.index if path == "/" else b"data"
            return status, h, body
        return 404, h, b""


def build_web(root: Path, *, legal: bool = True, well_known: bool = True, notices: bool = True,
              manifest: bool = True) -> Path:
    web = root / "web"
    for rel in ("main.1.dart.wasm", "main.1.dart.js", "main.1.dart.mjs", "canvaskit/v1/skwasm.wasm",
                "assets/fonts/fallback/noto/a.woff2", "index.html", "assets/FontManifest.json",
                "assets/AssetManifest.bin", "flutter_bootstrap.js", "robots.txt"):
        path = web / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"x")
    if manifest:
        (web / "manifest.webmanifest").write_bytes(b"{}")
    if notices:
        (web / "assets/NOTICES").write_bytes(b"n")
    if legal:
        (web / "legal-notice").mkdir(exist_ok=True)
    if well_known:
        (web / ".well-known").mkdir(exist_ok=True)
        (web / ".well-known/assetlinks.json").write_bytes(b"[]")
    return web


class SmokeTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.headers_file = self.tmp / "headers.conf"
        self.headers_file.write_text(SEC_HEADERS, encoding="utf-8")

    def args(self, web: Path, **overrides):
        values = dict(web=str(web), port=8080, headers=str(self.headers_file), tls=False, cafile=None,
                      host="app.test", redirect_port=0, no_healthz=False, allow_server_version=False)
        values.update(overrides)
        return types.SimpleNamespace(**values)

    def run_smoke(self, faults=None, web=None, **overrides):
        web = web or build_web(self.tmp)
        server = FakeServer(web, set(faults or ()))
        with mock.patch.object(hosting_check, "Client", server.client):
            return hosting_check.smoke(self.args(web, **overrides)), server

    def assertFault(self, fault, needle, **overrides):
        errors, _ = self.run_smoke({fault}, **overrides)
        self.assertTrue(any(needle in e for e in errors), (fault, needle, errors))

    def test_correct_server_has_no_problems(self):
        errors, server = self.run_smoke()
        self.assertEqual(errors, [])
        paths = {c[0] for c in server.calls}
        self.assertIn("/main.1.dart.wasm", paths)
        self.assertIn("/healthz", paths)

    def test_security_header_problems(self):
        self.assertFault("sec", "header x-frame-options wrong or missing")
        self.assertFault("dup", "appears 2 times")
        self.assertFault("cors", "unexpected Access-Control-Allow-Origin")
        self.assertFault("version", "Server header leaks a version")

    def test_server_version_is_tolerated_when_allowed(self):
        errors, _ = self.run_smoke({"version"}, allow_server_version=True)
        self.assertEqual(errors, [])

    def test_caching_etag_and_conditional_problems(self):
        self.assertFault("cache", "/robots.txt: Cache-Control 'wrong', expected")
        self.assertFault("status", "/robots.txt: status 500, expected 200")
        self.assertFault("etag", "no ETag")
        self.assertFault("304", "If-None-Match gave 200, expected 304")
        self.assertFault("304body", "304 with a body")
        self.assertFault("304cache", "304 without Cache-Control")

    def test_compression_and_mime_problems(self):
        self.assertFault("gzip", "no gzip")
        self.assertFault("vary", "no Vary: Accept-Encoding")
        self.assertFault("ctype", "Content-Type 'text/plain', expected application/wasm")
        self.assertFault("notices", "assets/NOTICES is not compressed")

    def test_spa_and_not_found_problems(self):
        self.assertFault("spa", "expected 200 (SPA fallback)")
        self.assertFault("spa_cache", "Cache-Control x")
        self.assertFault("spa_body", "body is not index.html")
        self.assertFault("notfound", "expected 404")
        self.assertFault("legal", "/privacy/: status 500, expected 200")
        self.assertFault("legal404", "no SPA fallback for legal pages")
        self.assertFault("redirect", "expected 301 to /legal-notice/")

    def test_hidden_files_and_health(self):
        self.assertFault("leak", "content leaked")
        self.assertFault("leak", "expected 403 or 404")
        errors, _ = self.run_smoke({"403"})
        self.assertEqual(errors, [])
        self.assertFault("health", "/healthz: 503")
        errors, server = self.run_smoke({"health"}, no_healthz=True)
        self.assertEqual(errors, [])
        self.assertNotIn("/healthz", {c[0] for c in server.calls})

    def test_missing_build_files_are_reported(self):
        web = self.tmp / "empty"
        web.mkdir()
        errors, _ = self.run_smoke(web=web)
        self.assertIn(f"no file main.*.dart.wasm in {web}", errors)
        self.assertIn(f"no file canvaskit/*/skwasm.wasm in {web}", errors)

    def test_missing_expected_headers_file_is_reported(self):
        self.headers_file.write_text("# nothing\n", encoding="utf-8")
        errors, _ = self.run_smoke()
        self.assertIn(f"no expected headers in {self.headers_file}", errors)

    def test_optional_build_parts_are_skipped_when_absent(self):
        web = build_web(self.tmp / "slim", legal=False, well_known=False, notices=False, manifest=False)
        errors, server = self.run_smoke(web=web)
        self.assertEqual(errors, [])
        paths = {c[0] for c in server.calls}
        self.assertNotIn("/legal-notice/", paths)
        self.assertNotIn("/.well-known/assetlinks.json", paths)
        self.assertNotIn("/assets/NOTICES", paths)
        self.assertNotIn("/manifest.webmanifest", paths)

    def test_redirect_from_plain_http_port(self):
        calls = []

        class Plain:
            def __init__(self, *a):
                calls.append(a)

            def get(self, path, headers=None, method="GET"):
                return 301, [("Location", "https://app.test/radio/favoriten")], b""

        server = FakeServer(build_web(self.tmp))

        def factory(host, port, tls, vhost, cafile=None):
            return Plain(host, port, tls, vhost) if port == 8000 else server

        with mock.patch.object(hosting_check, "Client", factory):
            errors = hosting_check.smoke(self.args(self.tmp / "web", redirect_port=8000))
        self.assertEqual(errors, [])
        self.assertEqual(calls, [("127.0.0.1", 8000, False, "app.test")])

    def test_redirect_problems(self):
        class Plain:
            def __init__(self, status, location):
                self.status, self.location = status, location

            def get(self, path, headers=None, method="GET"):
                return self.status, [("Location", self.location)], b""

        server = FakeServer(build_web(self.tmp))
        for plain in (Plain(200, "https://app.test/radio/favoriten"), Plain(301, "https://other/radio/favoriten")):
            def factory(host, port, tls, vhost, cafile=None, plain=plain):
                return plain if port == 8000 else server

            with mock.patch.object(hosting_check, "Client", factory):
                errors = hosting_check.smoke(self.args(self.tmp / "web", redirect_port=8000))
            self.assertEqual(len(errors), 1, errors)
            self.assertIn("HTTP redirect", errors[0])


class MainTest(unittest.TestCase):
    def run_main(self, argv):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            return hosting_check.main(argv), out.getvalue(), err.getvalue()

    def test_consistency_ok_on_the_repository(self):
        code, out, _ = self.run_main(["consistency", "--root", str(REPO)])
        self.assertEqual((code, out.strip()), (0, "hosting_check consistency: OK"))

    def test_consistency_problems_are_printed_as_list(self):
        with mock.patch.object(hosting_check, "consistency", return_value=["a", "b"]):
            code, _, err = self.run_main(["consistency"])
        self.assertEqual(code, 1)
        self.assertIn("2 problem(s)", err)
        self.assertIn("- a\n- b\n", err)

    def test_smoke_problems_are_printed_as_annotations(self):
        with mock.patch.object(hosting_check, "smoke", return_value=["broken"]) as smoke:
            code, _, err = self.run_main(["smoke", "--port", "81", "--tls", "--cafile", "c.pem",
                                          "--redirect-port", "80", "--no-healthz", "--allow-server-version"])
        self.assertEqual(code, 1)
        self.assertIn("::error::broken", err)
        args = smoke.call_args.args[0]
        self.assertEqual((args.port, args.tls, args.cafile, args.redirect_port, args.no_healthz,
                          args.allow_server_version, args.host, args.web),
                         (81, True, "c.pem", 80, True, True, "app.linefm.de", "build/web"))

    def test_smoke_ok(self):
        with mock.patch.object(hosting_check, "smoke", return_value=[]):
            code, out, _ = self.run_main(["smoke", "--port", "8080"])
        self.assertEqual((code, out.strip()), (0, "hosting_check smoke: OK"))

    def test_command_is_required(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as raised:
            hosting_check.main([])
        self.assertEqual(raised.exception.code, 2)

    def test_script_entry_point_exits_with_main_status(self):
        with mock.patch.object(sys, "argv", ["hosting_check.py", "consistency", "--root", str(REPO)]), \
                contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(REPO / "tool" / "hosting_check.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
