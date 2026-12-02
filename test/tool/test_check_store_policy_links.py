"""Unit tests for tool/check_store_policy_links.py (standard library only, no network).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import io
import json
import os
import runpy
import sys
import tempfile
import urllib.error
import unittest
from contextlib import redirect_stderr, redirect_stdout
from email.message import Message
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("policy_links", ROOT / "tool/check_store_policy_links.py")
assert _spec is not None and _spec.loader is not None
pl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pl)


class _Response(io.BytesIO):
    def __init__(self, body: bytes) -> None:
        super().__init__(body)
        self.headers = Message()
        self.headers["Content-Type"] = "text/html; charset=utf-8"

    def __enter__(self):
        return self

    def __exit__(self, *_exc) -> None:
        self.close()


def _http_error(code: int, retry_after: str | None = None) -> urllib.error.HTTPError:
    headers = Message()
    if retry_after:
        headers["Retry-After"] = retry_after
    return urllib.error.HTTPError("https://x.test/", code, "err", headers, None)


class ExtractTest(unittest.TestCase):
    def test_links_are_unique_and_trimmed(self) -> None:
        text = "See <https://a.test/x>, [b](https://b.test/y). Again https://a.test/x."
        self.assertEqual(pl.extract_urls(text), ["https://a.test/x", "https://b.test/y"])

    def test_document_has_links_and_all_are_in_baseline(self) -> None:
        urls = pl.extract_urls(pl.DOC.read_text(encoding="utf-8"))
        self.assertGreater(len(urls), 30)
        baseline = json.loads(pl.BASELINE.read_text(encoding="utf-8"))
        self.assertEqual(sorted(set(urls) - set(baseline)), [])


class NormalizeTest(unittest.TestCase):
    def test_scripts_tags_and_tokens_removed(self) -> None:
        page = "<html><script>var t=1</script><style>p{}</style><p>Policy&nbsp;text</p>" \
               "<span>build 0123456789abcdef0123</span></html>"
        self.assertEqual(pl.normalize(page), "Policy text build")

    def test_whitespace_does_not_change_hash(self) -> None:
        self.assertEqual(pl.digest(pl.normalize("<p>a  b</p>")), pl.digest(pl.normalize("<p>a\n b</p>")))


class FetchTest(unittest.TestCase):
    def test_ok(self) -> None:
        state, body = pl.fetch("https://x.test/", opener=lambda _r, **_k: _Response(b"<p>hi</p>"), sleep=lambda s: None)
        self.assertEqual((state, body), ("ok", "<p>hi</p>"))

    def test_not_found_is_broken_without_retry(self) -> None:
        calls = []

        def opener(_request, **_kwargs):
            calls.append(1)
            raise _http_error(404)

        self.assertEqual(pl.fetch("https://x.test/", opener=opener, sleep=lambda s: None), ("broken", "HTTP 404"))
        self.assertEqual(len(calls), 1)

    def test_rate_limit_retries_then_recovers(self) -> None:
        answers = [_http_error(429, "7"), _http_error(503)]
        waits = []

        def opener(_request, **_kwargs):
            if answers:
                raise answers.pop(0)
            return _Response(b"ok")

        self.assertEqual(pl.fetch("https://x.test/", opener=opener, sleep=waits.append)[0], "ok")
        self.assertEqual(waits, [7, 20])

    def test_persistent_rate_limit_is_transient(self) -> None:
        def opener(_request, **_kwargs):
            raise _http_error(429)

        state, reason = pl.fetch("https://x.test/", opener=opener, sleep=lambda s: None)
        self.assertEqual((state, reason), ("transient", "HTTP 429"))

    def test_network_error_is_transient(self) -> None:
        def opener(_request, **_kwargs):
            raise urllib.error.URLError("timed out")

        self.assertEqual(pl.fetch("https://x.test/", opener=opener, sleep=lambda s: None)[0], "transient")


class CompareTest(unittest.TestCase):
    def test_groups_and_attention(self) -> None:
        results = {
            "https://a": ("ok", "h1"),
            "https://b": ("ok", "h2"),
            "https://c": ("ok", "h3"),
            "https://d": ("broken", "HTTP 404"),
            "https://e": ("transient", "HTTP 429"),
        }
        groups = pl.compare(results, {"https://a": "h1", "https://b": "old"})
        self.assertEqual(groups["ok"], ["https://a"])
        self.assertEqual(groups["changed"], ["https://b"])
        self.assertEqual(groups["new"], ["https://c"])
        self.assertEqual(groups["broken"], ["https://d (HTTP 404)"])
        self.assertTrue(pl.needs_attention(groups))
        self.assertIn("Text changed", pl.report(groups))

    def test_transient_alone_needs_no_attention(self) -> None:
        groups = pl.compare({"https://a": ("transient", "HTTP 503")}, {"https://a": "h"})
        self.assertFalse(pl.needs_attention(groups))

    def test_report_without_findings_lists_only_the_unchanged_count(self) -> None:
        groups = pl.compare({"https://a": ("ok", "h")}, {"https://a": "h"})
        self.assertEqual(pl.report(groups), "## Store policy pages\n\nUnchanged: 1\n")

    def test_http_error_without_headers_is_still_retried(self) -> None:
        error = _http_error(500)
        error.hdrs = None  # type: ignore[assignment]
        answers = [error]

        def opener(_request, **_kwargs):
            if answers:
                raise answers.pop(0)
            return _Response(b"fine")

        self.assertEqual(pl.fetch("https://x.test/", opener=opener, sleep=lambda s: None)[0], "ok")


class MainTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        self.doc = root / "POLICIES.md"
        self.baseline = root / "baseline.json"
        self.report = root / "report.md"
        self.output = root / "gh_output"
        self.doc.write_text("[a](https://a.test/p) and https://b.test/q\n", encoding="utf-8")
        self.fetched = {
            "https://a.test/p": ("ok", "<p>same</p>"),
            "https://b.test/q": ("transient", "HTTP 503"),
        }
        for patch in (mock.patch.object(pl, "DOC", self.doc),
                      mock.patch.object(pl, "BASELINE", self.baseline),
                      mock.patch.object(pl, "fetch", side_effect=lambda url: self.fetched[url]),
                      mock.patch.dict(os.environ, {}, clear=False)):
            patch.start()
            self.addCleanup(patch.stop)
        os.environ.pop("GITHUB_OUTPUT", None)

    def run_main(self, argv: list[str]) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            return pl.main(argv), out.getvalue(), err.getvalue()

    def test_document_without_links_is_unusable(self) -> None:
        self.doc.write_text("no links\n", encoding="utf-8")
        code, _, err = self.run_main([])
        self.assertEqual(code, 2)
        self.assertIn("No links found", err)

    def test_new_page_without_baseline_sets_attention_and_writes_report(self) -> None:
        os.environ["GITHUB_OUTPUT"] = str(self.output)
        code, out, _ = self.run_main(["--report", str(self.report)])
        self.assertEqual(code, 0)
        self.assertIn("ok        https://a.test/p", out)
        self.assertIn("transient https://b.test/q", out)
        self.assertIn("No baseline entry yet", self.report.read_text(encoding="utf-8"))
        self.assertEqual(self.output.read_text(encoding="utf-8"), "attention=true\n")
        self.assertFalse(self.baseline.exists())

    def test_unchanged_pages_need_no_attention(self) -> None:
        self.baseline.write_text(json.dumps({"https://a.test/p": pl.digest("same")}), encoding="utf-8")
        os.environ["GITHUB_OUTPUT"] = str(self.output)
        code, _, _ = self.run_main([])
        self.assertEqual(code, 0)
        self.assertEqual(self.output.read_text(encoding="utf-8"), "attention=false\n")
        self.assertFalse(self.report.exists())

    def test_update_baseline_keeps_hash_of_transient_pages(self) -> None:
        self.baseline.write_text(json.dumps({"https://b.test/q": "old-hash", "https://gone": "x"}),
                                 encoding="utf-8")
        code, out, _ = self.run_main(["--update-baseline"])
        self.assertEqual(code, 0)
        stored = json.loads(self.baseline.read_text(encoding="utf-8"))
        self.assertEqual(stored, {"https://a.test/p": pl.digest("same"), "https://b.test/q": "old-hash"})
        self.assertIn("Baseline written: 2 pages", out)

    def test_update_baseline_drops_transient_page_without_old_hash(self) -> None:
        code, _, _ = self.run_main(["--update-baseline"])
        self.assertEqual(code, 0)
        self.assertEqual(list(json.loads(self.baseline.read_text(encoding="utf-8"))), ["https://a.test/p"])

    def test_script_entry_point_exits_with_main_status(self) -> None:
        with mock.patch.object(sys, "argv", ["check_store_policy_links.py"]), \
                mock.patch("urllib.request.urlopen", side_effect=lambda *_a, **_k: _Response(b"<p>x</p>")), \
                redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(ROOT / "tool/check_store_policy_links.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
