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
      final b = f.readAsBytesSync();
      final w = ByteData.sublistView(b).getUint32(16);
      final h = ByteData.sublistView(b).getUint32(20);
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
        expect(File('web/${i['src']}').existsSync(), isTrue);
      }
    }
  });

  test('no related_applications, store apps preferred off', () {
    expect(manifest.containsKey('related_applications'), isFalse);
    expect(manifest['prefer_related_applications'], isFalse);
  });
}
