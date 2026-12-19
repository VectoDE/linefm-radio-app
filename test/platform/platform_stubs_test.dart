import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache_stub.dart'
    as cover_stub;
import 'package:linefm_radio/services/audio/native_audio_init_web.dart'
    as audio_web;

void main() {
  test('web and stub platform fallbacks are inert', () async {
    expect(await cover_stub.openCoverDiskCache(), isNull);
    audio_web.initNativeAudioBackend();
    expect(await audio_web.attachDesktopMediaControls(Object()), isNull);
  });
}
