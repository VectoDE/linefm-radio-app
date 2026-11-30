"""Unit tests for tool/check_english_code.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_english_code", ROOT / "tool/check_english_code.py")
assert _spec is not None and _spec.loader is not None
cc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cc)


class NameTest(unittest.TestCase):
    def test_german_file_names_are_found(self) -> None:
        for path in ("test/tool/einrichtung_vollstaendig_test.dart", "docs/assets/wecker.png", "lib/grün.dart"):
            self.assertEqual(len(cc.check_name(path)), 1, path)

    def test_english_and_allowed_names_pass(self) -> None:
        for path in ("lib/features/player/player_screen.dart", "web/license/index.html",
                     "fastlane/metadata/de-DE/title.txt"):
            self.assertEqual(cc.check_name(path), [], path)


class CodeTest(unittest.TestCase):
    def test_german_comment_and_identifier_are_found(self) -> None:
        self.assertEqual(len(cc.check_code("lib/a.dart", "// Laedt nur die Sender\n")), 1)
        self.assertEqual(len(cc.check_code("lib/a.dart", "final größe = 1;\n")), 1)

    def test_german_test_description_is_found(self) -> None:
        line = "test('zeigt den Titel und das Cover', () {});\n"  # english-code: allow
        found = cc.check_code("test/a_test.dart", line)
        self.assertTrue(any("[test]" in f for f in found))

    def test_upper_case_encoding_name_passes(self) -> None:
        sample = "# PKCS#8 DER prefix\nhex_to_der x key.der\n"
        self.assertEqual(cc.check_code("tool/a.sh", sample), [])
        german = "# der Schluessel\n"  # english-code: allow
        self.assertEqual(len(cc.check_code("tool/a.sh", german)), 1)

    def test_string_data_is_ignored(self) -> None:
        text = "expect(find.text('Sender und Favoriten'), findsOneWidget);\nconst t = '''\nNur für Tests\n''';\n"
        self.assertEqual(cc.check_code("test/a_test.dart", text), [])

    def test_code_spans_and_js_regex_are_ignored(self) -> None:
        self.assertEqual(cc.check_code("lib/a.dart", "/// Label `nur-noch:x` stays.\n"), [])
        self.assertEqual(cc.check_code("tool/a.mjs", "const b = { name: /^Zurück$/ };\n"), [])

    def test_allow_marker(self) -> None:
        self.assertEqual(cc.check_code("lib/a.dart", "// Grüße english-code: allow\n"), [])


class RepositoryTest(unittest.TestCase):
    def test_moved_stubs_exist_in_map(self) -> None:
        self.assertIn("docs/EINRICHTUNG.md", cc.moved_stubs())


if __name__ == "__main__":
    unittest.main()
