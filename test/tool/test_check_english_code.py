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


class NativeCodeTest(unittest.TestCase):
    def test_native_scope(self) -> None:
        for path in ("android/app/src/main/kotlin/de/x/Main.kt", "android/app/build.gradle.kts",
                     "ios/Runner/AppDelegate.swift", "macos/Runner/Win.swift", "linux/runner/app.cc",
                     "windows/runner/main.cpp", "windows/runner/win.h", "linux/CMakeLists.txt",
                     "ios/Runner/Bridge.m", "ios/Runner/Bridge.mm"):
            self.assertTrue(cc.is_native(path), path)
        for path in ("android/app/src/main/res/values/strings.xml", "ios/Runner/Info.plist",
                     "windows/flutter/CMakeLists.txt", "linux/flutter/CMakeLists.txt",
                     "linux/flutter/generated_plugin_registrant.cc",
                     "macos/Flutter/GeneratedPluginRegistrant.swift", "ios/Pods/Foo/Foo.swift",
                     "ios/Flutter/ephemeral/App.swift", "lib/main.dart"):
            self.assertFalse(cc.is_native(path), path)

    def test_german_kotlin_and_swift_comments_are_found(self) -> None:
        kotlin = "/** Oeffnet die App, wenn der Nutzer tippt. */\nfun open() {}\n"  # english-code: allow
        swift = "// Die App startet den Sender ueber das Widget\nlet x = 1\n"  # english-code: allow
        cmake = "# Starter landen im Bundle und werden uebernommen\n"  # english-code: allow
        self.assertEqual(len(cc.check_code("android/A.kt", kotlin)), 1)
        self.assertEqual(len(cc.check_code("ios/A.swift", swift)), 1)
        self.assertEqual(len(cc.check_code("linux/CMakeLists.txt", cmake)), 1)

    def test_native_strings_and_english_comments_pass(self) -> None:
        text = (
            "/// Station and the current track (it's not German).\n"
            'let title = german ? "Zuletzt gehört und nicht gespielt" : "Recently played"\n'
            "val label = \"Sender und Favoriten\" // Flutter's label\n"
        )
        self.assertEqual(cc.check_code("ios/A.swift", text), [])
        self.assertEqual(cc.check_code("android/A.kt", text), [])

    def test_native_line_marker_allows_german(self) -> None:
        self.assertEqual(cc.check_code("android/A.kt", "// Grüße english-code: allow\n"), [])


class RepositoryTest(unittest.TestCase):
    def test_moved_stubs_exist_in_map(self) -> None:
        self.assertIn("docs/EINRICHTUNG.md", cc.moved_stubs())


if __name__ == "__main__":
    unittest.main()
