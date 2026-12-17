@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:linefm_radio/data/artwork/cover_disk_cache_stub.dart'
    as cover_stub;
import 'package:linefm_radio/services/audio/native_audio_init_web.dart'
    as audio_web;
import 'package:test/test.dart';

void main() {
  test('cover disk cache stub is a no-op cache', () async {
    final cache = cover_stub.createCoverDiskCache();
    expect(await cache.read('https://example.invalid/cover.png'), isNull);
    await cache.write(
      'https://example.invalid/cover.png',
      Uint8List.fromList(<int>[1, 2, 3]),
    );
    expect(await cache.read('https://example.invalid/cover.png'), isNull);
  });

  test('web audio init needs no native setup', () async {
    audio_web.initNativeAudioBackend();
    expect(await audio_web.attachDesktopMediaControls(Object()), isNull);
  });
}
