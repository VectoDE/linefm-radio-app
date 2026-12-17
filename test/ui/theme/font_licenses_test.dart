import 'dart:convert';
import 'dart:typed_data';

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

Future<List<LicenseEntry>> _fontEntries() async {
  final entries = await LicenseRegistry.licenses.toList();
  return entries
      .where(
        (entry) =>
            entry.packages.contains('Poppins') ||
            entry.packages.contains('Syncopate'),
      )
      .toList();
}

String _textOf(LicenseEntry entry) {
  return entry.paragraphs.map((paragraph) => paragraph.text).join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('registers the bundled font licenses once by default', () async {
    registerFontLicenses();
    registerFontLicenses();

    final entries = await _fontEntries();
    expect(entries, isNotEmpty);
    expect(
      entries.any((entry) => entry.packages.contains('Poppins')),
      isTrue,
    );
    expect(
      entries.any((entry) => entry.packages.contains('Syncopate')),
      isTrue,
    );
  });

  test('registers license texts from an injected bundle', () async {
    registerFontLicenses(
      bundle: _FakeBundle(const {
        'assets/fonts/Poppins-OFL.txt': 'Poppins license text',
        'assets/fonts/Syncopate-OFL.txt': 'Syncopate license text',
      }),
    );

    final entries = await _fontEntries();
    final texts = entries.map(_textOf).toList();
    expect(texts, contains('Poppins license text'));
    expect(texts, contains('Syncopate license text'));
  });

  test('falls back to a pointer text when an asset is missing', () async {
    registerFontLicenses(bundle: _FakeBundle(const {}));

    final entries = await _fontEntries();
    final texts = entries.map(_textOf).toList();
    expect(
      texts.any(
        (text) => text.contains('assets/fonts/Poppins-OFL.txt'),
      ),
      isTrue,
    );
    expect(
      texts.any(
        (text) => text.contains('assets/fonts/Syncopate-OFL.txt'),
      ),
      isTrue,
    );
  });
}
