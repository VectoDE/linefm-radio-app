import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/test_doubles.dart';

/// Listener count only with `showListenerCount: true` (config/features.yaml).
void main() {
  Future<int?> listeners({required bool enabled}) async {
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig(showListenerCount: enabled),
        ),
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
        nowPlayingRepositoryProvider.overrideWithValue(
          FakeNowPlayingRepository(listeners: 42),
        ),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(listenersProvider, (_, _) {});
    addTearDown(sub.close);
    return container.read(listenersProvider.future);
  }

  test('default: off', () {
    expect(const AppConfig().showListenerCount, isFalse);
    expect(AppConfig.fromEnvironment().showListenerCount, isFalse);
  });

  test('off: no listener count', () async {
    expect(await listeners(enabled: false), isNull);
  });

  test('on: listener count is delivered', () async {
    expect(await listeners(enabled: true), 42);
  });
}
