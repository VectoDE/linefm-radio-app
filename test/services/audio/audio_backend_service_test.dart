import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/audio/audio_backend.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';

/// audio_service can be initialized once per isolate, so the default start
/// (no injected service) lives alone in this file. On Windows and Linux the
/// platform side of audio_service is its own no-op implementation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the default start registers the handler with audio_service', () async {
    // audio_service keeps its cover cache in the temporary directory.
    final dir = await Directory.systemTemp.createTemp('linefm_audio_test');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path,
          );
    addTearDown(() async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        null,
      );
    });
    final logged = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) =>
        logged.add(message ?? '');
    addTearDown(() => debugPrint = originalDebugPrint);

    final service = await initAudio(
      initBackend: () {},
      attachControls: (_) async => null,
    );

    expect(service, isA<LinefmAudioHandler>());
    expect(
      logged.where((m) => m.contains('AudioService.init failed')),
      isEmpty,
    );
    await service.dispose();
  });
}
