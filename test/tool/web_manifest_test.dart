import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = jsonDecode(
    File('web/manifest.webmanifest').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('screenshots exist with matching size and form factor', () {
    final shots = (manifest['screenshots'] as List)
        .cast<Map<String, dynamic>>();
    expect(shots.map((s) => s['form_factor']), containsAll(['narrow', 'wide']));
    for (final s in shots) {
      final f = File('web/${s['src']}');
      expect(f.existsSync(), isTrue, reason: '${s['src']}');
      final (w, h) = _webpSize(f.readAsBytesSync());
      expect(s['type'], 'image/webp');
      expect(s['sizes'], '${w}x$h');
      expect(w >= 320 && h >= 320 && w <= 3840 && h <= 3840, isTrue);
      final longer = w > h ? w : h;
      final shorter = w > h ? h : w;
      expect(longer / shorter <= 2.3, isTrue);
      expect(s['label'], isNotEmpty);
    }
  });

  test('shortcuts use the station deep link and existing icons', () {
    final shortcuts = (manifest['shortcuts'] as List)
        .cast<Map<String, dynamic>>();
    final stations = File('config/stations.yaml').readAsStringSync();
    expect(shortcuts, isNotEmpty);
    expect(shortcuts.length <= 4, isTrue);
    for (final s in shortcuts) {
      expect(s['url'], matches(RegExp(r'^\./\?station=[a-z0-9_-]{1,64}$')));
      final slug = (s['url'] as String).split('=').last;
      expect(stations, contains('kuerzel: $slug'), reason: slug);
      for (final i in (s['icons'] as List).cast<Map<String, dynamic>>()) {
        final f = File('web/${i['src']}');
        expect(f.existsSync(), isTrue);
        final (w, h) = _webpSize(f.readAsBytesSync());
        expect(i['sizes'], '${w}x$h');
        expect(i['type'], 'image/webp');
        expect(w >= 96 && w == h, isTrue, reason: '${i['src']}');
      }
    }
  });

  test('no related_applications, store apps preferred off', () {
    expect(manifest.containsKey('related_applications'), isFalse);
    expect(manifest['prefer_related_applications'], isFalse);
  });
}

/// Width and height of a WebP file (lossy VP8, lossless VP8L or extended
/// VP8X); fails the test for anything else.
(int, int) _webpSize(Uint8List b) {
  final d = ByteData.sublistView(b);
  expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF');
  expect(String.fromCharCodes(b.sublist(8, 12)), 'WEBP');
  switch (String.fromCharCodes(b.sublist(12, 16))) {
    case 'VP8 ':
      return (
        d.getUint16(26, Endian.little) & 0x3fff,
        d.getUint16(28, Endian.little) & 0x3fff,
      );
    case 'VP8L':
      final bits = d.getUint32(21, Endian.little);
      return ((bits & 0x3fff) + 1, ((bits >> 14) & 0x3fff) + 1);
    case 'VP8X':
      int u24(int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16;
      return (u24(24) + 1, u24(27) + 1);
  }
  fail('unknown WebP chunk');
}
