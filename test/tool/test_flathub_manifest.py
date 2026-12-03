"""Unit tests for tool/flathub_manifest.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("flathub_manifest", ROOT / "tool/flathub_manifest.py")
assert _spec is not None and _spec.loader is not None
fm = importlib.util.module_from_spec(_spec)
sys.modules["flathub_manifest"] = fm
_spec.loader.exec_module(fm)

SHA = "e59a96fcb0fcf48fcd46e8134cae64c26fdc3290"
MANIFEST = """modules:
  - name: linefm-radio
    build-commands:
      - flutter build linux --release --no-pub
    sources:
      - type: git
        url: https://github.com/VectoDE/linefm-radio-app.git
        tag: vX.Y.Z # release-tag
      - type: git
        url: https://github.com/flutter/flutter.git
        tag: 3.50.0 # flutter-version
        dest: flutter
"""
FVMRC = '{\n  "flutter": "3.50.0"\n}\n'


class FlathubManifestTest(unittest.TestCase):
    def test_pins_commit_for_a_proposed_change(self) -> None:
        out = fm.prepare(MANIFEST, FVMRC, SHA)
        self.assertIn(f"        commit: {SHA}\n", out)
        self.assertNotIn("release-tag", out)
        self.assertNotIn("vX.Y.Z", out)

    def test_pins_tag_and_commit_for_a_release(self) -> None:
        out = fm.prepare(MANIFEST, FVMRC, SHA, "v1.2.3")
        self.assertIn(f"        tag: v1.2.3\n        commit: {SHA}\n", out)

    def test_rejects_flutter_mismatch(self) -> None:
        with self.assertRaisesRegex(fm.ManifestError, "3.50.0 in the manifest, 3.51.0"):
            fm.prepare(MANIFEST, '{"flutter": "3.51.0"}', SHA)

    def test_rejects_bad_input(self) -> None:
        for commit, tag in (("abc", None), (SHA, "main"), (SHA, "1.2.3")):
            with self.subTest(commit=commit, tag=tag), self.assertRaises(fm.ManifestError):
                fm.prepare(MANIFEST, FVMRC, commit, tag)
        with self.assertRaises(fm.ManifestError):
            fm.prepare(MANIFEST.replace(" # release-tag", ""), FVMRC, SHA)
        with self.assertRaises(fm.ManifestError):
            fm.prepare(MANIFEST, "{}", SHA)

    def test_repository_manifest_matches_fvmrc(self) -> None:
        text = fm.SOURCE.read_text(encoding="utf-8")
        out = fm.prepare(text, fm.FVMRC.read_text(encoding="utf-8"), SHA)
        self.assertIn(f"commit: {SHA}", out)
        self.assertIn("--dart-define=UPDATER_ENABLED=false", out)
        self.assertIn("--no-pub", out)
        self.assertNotIn("release-tarball", out)

    def test_main_writes_the_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            with contextlib.redirect_stdout(io.StringIO()):
                code = fm.main(["--out", tmp, "--commit", SHA])
            self.assertEqual(code, 0)
            self.assertTrue((Path(tmp) / "flatpak-flutter.yml").is_file())
            with contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(fm.main(["--out", tmp, "--commit", "x"]), 1)


if __name__ == "__main__":
    unittest.main()
