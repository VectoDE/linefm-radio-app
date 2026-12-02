import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_wiring.dart';
import 'package:linefm_radio/services/sleep_timer/sleep_timer_service.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import 'alarm_services_helpers.dart';

class _Window extends NoopDesktopWindow {
  int shown = 0;

  @override
  Future<void> show() async => shown++;
}

/// Stand-in for the current track that a test can change.
class _TrackSource extends Notifier<AsyncValue<Track?>> {
  @override
  AsyncValue<Track?> build() => const AsyncLoading<Track?>();

  void set(AsyncValue<Track?> value) => state = value;
}

final _trackSource = NotifierProvider<_TrackSource, AsyncValue<Track?>>(
  _TrackSource.new,
);

/// Result of [future] once every pending microtask has run.
T _settled<T>(FakeAsync async, Future<T> future) {
  late T value;
  var done = false;
  unawaited(
    future.then((v) {
      value = v;
      done = true;
    }),
  );
  async.flushMicrotasks();
  expect(done, isTrue, reason: 'future did not complete');
  return value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer containerWith(
    FakeAsync async, {
    required FakePlatform platform,
    _Window? window,
    List<AlarmRule> rules = const <AlarmRule>[],
    Gateway? gateway,
    bool? isAndroid,
  }) {
    final prefs = InMemoryPrefsStore();
    _settled(async, prefs.writeAlarms(rules));
    return ProviderContainer(
      overrides: [
        ...noopServiceOverrides(
          alarm: false,
          sleepTimer: false,
          playback: false,
        ),
        playbackServiceProvider.overrideWithValue(Playback()),
        prefsProvider.overrideWithValue(prefs),
        currentTrackProvider.overrideWith((ref) => ref.watch(_trackSource)),
        ...alarmAndSleepOverrides(
          permissions: gateway ?? Gateway(exact: true),
          window: window,
          isAndroid: isAndroid,
          platformFactory: (_) => platform,
          retryDelay: Duration.zero,
        ),
      ],
    );
  }

  group('permission hooks', () {
    test('Android checks the system and opens its settings', () {
      fakeAsync((async) {
        final gateway = Gateway(exact: false);
        final container = containerWith(
          async,
          platform: FakePlatform(),
          gateway: gateway,
          isAndroid: true,
        );

        expect(
          _settled(async, container.read(alarmPermissionCheckProvider)()),
          isFalse,
        );
        _settled(async, container.read(alarmOpenSystemSettingsProvider)());
        expect(gateway.opened, 1);
        expect(
          _settled(async, container.read(alarmStatusCheckProvider)()).exactOk,
          isFalse,
        );
        expect(
          _settled(async, container.read(alarmRescheduleFlagProvider)()),
          isFalse,
        );
        _settled(async, container.read(alarmOpenFullScreenSettingsProvider)());
        container.dispose();
      });
    });
  });

  group('alarm coordinator', () {
    final oneOff = rule(id: 'r1');
    const ring = AlarmRing(ruleId: 'r1', handle: 1);

    test('a ring starts the station, shows the window, saves the rule', () {
      fakeAsync((async) {
        final platform = FakePlatform();
        final window = _Window();
        final container = containerWith(
          async,
          platform: platform,
          window: window,
          rules: <AlarmRule>[oneOff],
        );
        final coordinator = container.read(alarmCoordinatorProvider);
        async.flushMicrotasks();

        platform.controller.add(ring);
        // The stream timeout of the coordinator (45 s) has to run out: the
        // test player never reports a running stream by itself.
        async.elapse(const Duration(seconds: 50));

        expect(window.shown, 1);
        expect(platform.scheduled.map((r) => r.id), contains('r1'));
        expect(
          container.read(alarmProvider).single.enabled,
          isFalse,
          reason: 'one-off rule switches itself off after ringing',
        );
        expect(coordinator, isA<DefaultAlarmCoordinator>());

        container.dispose();
        async.flushMicrotasks();
      });
    });

    test('without a window of its own the desktop window is used', () {
      fakeAsync((async) {
        final platform = FakePlatform();
        final container = containerWith(
          async,
          platform: platform,
          rules: <AlarmRule>[oneOff],
        );
        container.read(alarmCoordinatorProvider);
        async.flushMicrotasks();

        platform.controller.add(ring);
        // The stream timeout of the coordinator (45 s) has to run out: the
        // test player never reports a running stream by itself.
        async.elapse(const Duration(seconds: 50));

        expect(container.read(alarmProvider).single.enabled, isFalse);
        container.dispose();
        async.flushMicrotasks();
      });
    });

    test('other rules stay untouched when one has fired', () {
      fakeAsync((async) {
        final platform = FakePlatform();
        final other = rule(id: 'r2', hour: 9);
        final container = containerWith(
          async,
          platform: platform,
          rules: <AlarmRule>[oneOff, other],
        );
        container.read(alarmCoordinatorProvider);
        async.flushMicrotasks();

        platform.controller.add(ring);
        // The stream timeout of the coordinator (45 s) has to run out: the
        // test player never reports a running stream by itself.
        async.elapse(const Duration(seconds: 50));

        final rules = container.read(alarmProvider);
        expect(rules.firstWhere((r) => r.id == 'r1').enabled, isFalse);
        expect(rules.firstWhere((r) => r.id == 'r2').enabled, isTrue);
        container.dispose();
        async.flushMicrotasks();
      });
    });

    test('the platform of this device is used by default', () {
      fakeAsync((async) {
        final prefs = InMemoryPrefsStore();
        final container = ProviderContainer(
          overrides: [
            ...noopServiceOverrides(alarm: false, sleepTimer: false),
            prefsProvider.overrideWithValue(prefs),
            ...alarmAndSleepOverrides(),
          ],
        );

        final coordinator = container.read(alarmCoordinatorProvider);
        async.flushMicrotasks();

        expect(coordinator, isA<DefaultAlarmCoordinator>());
        container.dispose();
        async.flushMicrotasks();
      });
    });
  });

  group('sleep timer', () {
    test('title changes reach the timer, loading states do not', () {
      fakeAsync((async) {
        final container = containerWith(async, platform: FakePlatform());
        final service = container.read(sleepTimerServiceProvider);
        expect(service, isA<DefaultSleepTimerService>());

        void change(AsyncValue<Track?> value) {
          container.read(_trackSource.notifier).set(value);
          container.read(currentTrackProvider);
          async.flushMicrotasks();
        }

        change(const AsyncData<Track?>(Track(artist: 'A', title: 'B')));
        change(const AsyncLoading<Track?>());
        change(const AsyncData<Track?>(Track(artist: 'C', title: 'D')));

        _settled(async, service.start(const SleepTimerMinutes(5)));
        expect(service.state.isActive, isTrue);

        container.dispose();
        async.flushMicrotasks();
      });
    });
  });
}
