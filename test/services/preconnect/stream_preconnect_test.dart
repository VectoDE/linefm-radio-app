import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect.dart';

import '../../support/in_memory_prefs_store.dart';

class _RecordingSink implements PreconnectSink {
  final log = <String>[];

  @override
  void preconnect(List<String> origins) => log.add('add ${origins.join(',')}');

  @override
  void remove(List<String> origins) => log.add('remove ${origins.join(',')}');
}

Future<ProviderContainer> _container(
  _RecordingSink sink, {
  AppSettings settings = const AppSettings(),
  bool storageConfirmed = false,
}) async {
  final prefs = InMemoryPrefsStore();
  await prefs.setStorageConsent(value: storageConfirmed);
  await prefs.writeSettings(settings);
  final c = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      preconnectSinkProvider.overrideWithValue(sink),
    ],
  );
  addTearDown(c.dispose);
  c.read(streamPreconnectProvider);
  return c;
}

void _set(ProviderContainer c, {required bool on}) => c
    .read(settingsProvider.notifier)
    .update((s) => s.copyWith(preloadStreams: on));

void main() {
  final add = 'add ${lautStreamOrigins.join(',')}';
  final remove = 'remove ${lautStreamOrigins.join(',')}';

  test('off by default: no connection to laut.fm', () async {
    expect(const AppSettings().preloadStreams, isFalse);
    final sink = _RecordingSink();
    await _container(sink);
    expect(sink.log, isEmpty);
  });

  test('acknowledging the storage notice alone does not preconnect', () async {
    final sink = _RecordingSink();
    final c = await _container(sink);
    await c.read(storageConsentProvider.notifier).set(value: true);
    expect(sink.log, isEmpty);
  });

  test('opt-in preconnects exactly once', () async {
    final sink = _RecordingSink();
    final c = await _container(sink);
    _set(c, on: true);
    _set(c, on: true);
    expect(sink.log, <String>[add]);
  });

  test('a stored opt-in preconnects at start', () async {
    final sink = _RecordingSink();
    await _container(
      sink,
      settings: const AppSettings(preloadStreams: true),
      storageConfirmed: true,
    );
    expect(sink.log, <String>[add]);
    expect(lautStreamOrigins, everyElement(startsWith('https://')));
  });

  test('revoking removes the links and stops further ones', () async {
    final sink = _RecordingSink();
    final c = await _container(sink);
    _set(c, on: true);
    _set(c, on: false);
    await c.read(storageConsentProvider.notifier).set(value: true);
    expect(sink.log, <String>[add, remove]);
  });
}
