@TestOn('browser')
library;

import 'package:linefm_radio/data/artwork/cover_disk_cache_stub.dart'
    as cover_stub;
import 'package:linefm_radio/services/audio/native_audio_init_web.dart'
    as audio_web;
import 'package:test/test.dart';

void main() {
  test('cover disk cache stub opens no cache on web', () async {
    expect(await cover_stub.openCoverDiskCache(), isNull);
  });

  test('web audio init needs no native setup', () async {
    audio_web.initNativeAudioBackend();
    expect(await audio_web.attachDesktopMediaControls(Object()), isNull);
  });
}
