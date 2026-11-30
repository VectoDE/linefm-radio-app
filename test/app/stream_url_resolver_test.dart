import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

import '../support/in_memory_prefs_store.dart';

/// Player without sound.
class _SilentPlayer implements RadioPlayer {
  final StreamController<RadioSignal> _signals =
      StreamController<RadioSignal>.broadcast(sync: true);

  @override
  Stream<RadioSignal> get signals => _signals.stream;

  @override
  Stream<void> get progress => const Stream<void>.empty();

  @override
  Future<void> load(Uri url) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() => _signals.close();
}

/// laut.fm API with a fixed response for stream_url.
class _Api implements LautApi {
  _Api(this.answer);

  final Future<String?> Function() answer;
  int calls = 0;

  @override
  Future<Track?> currentSong(String slug) async => null;

  @override
  Future<List<Track>> lastSongs(String slug) async => const <Track>[];

  @override
  Future<int?> listeners(String slug) async => null;

  @override
  Future<List<ScheduleSlot>> schedule(String slug) async =>
      const <ScheduleSlot>[];

  @override
  Future<String?> streamUrl(String slug) {
    calls++;
    return answer();
  }
}

void main() {
  final rap = stationBySlug('linefmrap')!;

  Future<(Uri, Uri, _Api)> resolveTwice(
    Future<String?> Function() answer,
  ) async {
    final api = _Api(answer);
    final handler = LinefmAudioHandler(player: _SilentPlayer());
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
        playbackServiceProvider.overrideWithValue(handler),
        lautApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    container.read(playerControllerProvider);
    final first = await handler.streamUrlResolver(rap);
    final second = await handler.streamUrlResolver(rap);
    return (first, second, api);
  }

  group('stream URL (PlayerController)', () {
    test('https URL from the API is taken and remembered', () async {
      final (a, b, api) = await resolveTwice(
        () async => 'https://linefmrap.stream.laut.fm/linefmrap',
      );
      expect(a, Uri.parse('https://linefmrap.stream.laut.fm/linefmrap'));
      expect(b, a);
      expect(api.calls, 1, reason: 'second call from the memory cache');
    });

    test('without a response: fallback URL, no remembering', () async {
      final (a, _, api) = await resolveTwice(() async => null);
      expect(a, Uri.parse(rap.fallbackStreamUrl));
      expect(api.calls, 2);
    });

    test('http instead of https: fallback', () async {
      final (a, _, _) = await resolveTwice(
        () async => 'http://linefmrap.stream.laut.fm/linefmrap',
      );
      expect(a, Uri.parse(rap.fallbackStreamUrl));
    });

    test('API error: fallback', () async {
      final (a, _, _) = await resolveTwice(() async => throw Exception('x'));
      expect(a, Uri.parse(rap.fallbackStreamUrl));
    });
  });
}
