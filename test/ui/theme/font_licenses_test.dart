import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/ui/theme/font_licenses.dart';

class _FakeBundle extends AssetBundle {
  _FakeBundle(this.texts);

  final Map<String, String> texts;

  @override
  Future<ByteData> load(String key) async {
    final text = texts[key];
    if (text == null) {
      throw FlutterError('missing asset $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final text = texts[key];
    if (text == null) {
      throw FlutterError('missing asset $key');
    }
    return text;
  }

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) async {
    return parser(await loadString(key));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('registers bundled, injected and fallback font licenses', () async {
    registerFontLicenses();
    registerFontLicenses();
    registerFontLicenses(
      bundle: _FakeBundle(const <String, String>{
        'assets/fonts/OFL.txt': 'Poppins license text',
        'assets/fonts/LICENSE-Syncopate-Apache2.txt': 'Syncopate license text',
      }),
    );
    registerFontLicenses(bundle: _FakeBundle(const <String, String>{}));

    final entries = await LicenseRegistry.licenses.toList();
    final fontEntries = entries.where((entry) {
      return entry.packages.contains('Poppins') ||
          entry.packages.contains('Syncopate');
    }).toList();
    final texts = fontEntries
        .map((entry) => entry.paragraphs.map((p) => p.text).join('\n'))
        .toList();

    expect(fontEntries, isNotEmpty);
    expect(texts, contains('Poppins license text'));
    expect(texts, contains('Syncopate license text'));
    expect(texts.any((t) => t.contains('Poppins')), isTrue);
    expect(texts.any((t) => t.contains('Syncopate')), isTrue);
  });
}
