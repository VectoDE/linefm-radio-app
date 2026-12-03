import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/audio/audio_backend.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';

import 'audio_handler_helpers.dart';

class _SessionFailsHandler extends LinefmAudioHandler {
  _SessionFailsHandler() : super(player: FakeRadioPlayer());

  @override
  Future<void> initSession() async => throw StateError('no audio session');
}

Future<LinefmAudioHandler> _fakeHandler(AudioServiceConfig config) async =>
    handler(FakeRadioPlayer());

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<AudioServiceConfig> configFor(TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    late AudioServiceConfig seen;
    final service = await initAudio(
      initBackend: () {},
      startService: (config) {
        seen = config;
        return _fakeHandler(config);
      },
      attachControls: (_) async => null,
    );
    await service.dispose();
    return seen;
  }

  test('Linux names the notification channel after the MPRIS name', () async {
    final config = await configFor(TargetPlatform.linux);
    expect(config.androidNotificationChannelId, mprisName);
    expect(config.androidNotificationChannelName, 'LINEFM Radio');
  });

  test(
    'other platforms use the audio channel and the localized name',
    () async {
      final config = await configFor(TargetPlatform.android);
      expect(config.androidNotificationChannelId, audioNotificationChannelId);
      expect(config.androidNotificationChannelName, isNotEmpty);
      expect(config.androidNotificationChannelName, isNot('LINEFM Radio'));
    },
  );

  test('the notification suits live radio', () async {
    final config = await configFor(TargetPlatform.android);
    expect(config.androidNotificationIcon, audioNotificationIcon);
    expect(config.androidNotificationOngoing, isTrue);
    expect(config.notificationColor, LinefmPalette.ink);
    expect(config.fastForwardInterval, const Duration(seconds: 1));
    expect(config.rewindInterval, const Duration(seconds: 1));
    expect(config.androidBrowsableRootExtras, isNotNull);
  });

  test('the native backend starts before anything else', () async {
    final calls = <String>[];
    final service = await initAudio(
      initBackend: () => calls.add('backend'),
      startService: (config) {
        calls.add('service');
        return _fakeHandler(config);
      },
      attachControls: (_) async {
        calls.add('controls');
        return null;
      },
    );
    await service.dispose();
    expect(calls, <String>['backend', 'service', 'controls']);
  });

  test('a failing audio service falls back to a plain handler', () async {
    final service = await initAudio(
      initBackend: () {},
      startService: (_) async => throw StateError('no audio service'),
      attachControls: (_) async => null,
    );
    expect(service, isA<LinefmAudioHandler>());
    await service.dispose();
  });

  test('a failing audio session does not stop the start', () async {
    final service = _SessionFailsHandler();
    final result = await initAudio(
      initBackend: () {},
      startService: (_) async => service,
      attachControls: (_) async => null,
    );
    expect(result, same(service));
    await service.dispose();
  });

  // Keep this test last: the desktop controls live in a global.
  test('the desktop media controls attach once and are kept', () async {
    final attached = <AudioHandler>[];
    final first = await initAudio(
      initBackend: () {},
      startService: _fakeHandler,
      attachControls: (h) async {
        attached.add(h);
        return Object();
      },
    );
    final second = await initAudio(
      initBackend: () {},
      startService: _fakeHandler,
      attachControls: (h) async {
        attached.add(h);
        return Object();
      },
    );
    expect(attached, <AudioHandler>[first as AudioHandler]);
    await first.dispose();
    await second.dispose();
  });
}
