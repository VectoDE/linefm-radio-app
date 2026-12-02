import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/alarm/alarm_bootstrap.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';

import 'feature_host.dart';

class _Coordinator implements AlarmCoordinator {
  final ValueNotifier<AlarmRinging?> notifier = ValueNotifier<AlarmRinging?>(
    null,
  );
  final List<String> snoozed = <String>[];
  final List<String> dismissed = <String>[];

  @override
  ValueListenable<AlarmRinging?> get ringing => notifier;

  @override
  Future<void> rescheduleAll(List<AlarmRule> rules) async {}

  @override
  Future<void> snooze(String ruleId) async => snoozed.add(ruleId);

  @override
  Future<void> dismiss(String ruleId) async => dismissed.add(ruleId);
}

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  testWidgets('the ringing banner shows the station and its two actions', (
    tester,
  ) async {
    final coordinator = _Coordinator();
    final host = FeatureHost(
      noopAlarm: false,
      extra: [alarmCoordinatorProvider.overrideWithValue(coordinator)],
    );
    useSize(tester, 400, 800);
    await tester.pumpWidget(
      host.app(const AlarmBootstrap(child: SizedBox()), scaffold: false),
    );
    await tester.pump();
    expect(find.text(de.alarmSnooze), findsNothing);

    final station = stationsCatalog.first;
    coordinator.notifier.value = AlarmRinging(ruleId: 'r1', station: station);
    await tester.pump();
    expect(find.text(de.alarmRingingBody(station.displayName)), findsOneWidget);
    await tester.tap(find.text(de.alarmSnooze));
    await tester.tap(find.text(de.alarmDismiss));
    expect(coordinator.snoozed, <String>['r1']);
    expect(coordinator.dismissed, <String>['r1']);

    coordinator.notifier.value = null;
    await tester.pump();
    expect(find.text(de.alarmSnooze), findsNothing);
  });

  group('alarm hooks', () {
    test('defaults allow everything and do nothing', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(await container.read(alarmPermissionCheckProvider)(), isTrue);
      await container.read(alarmOpenSystemSettingsProvider)();
      await container.read(alarmOpenFullScreenSettingsProvider)();
      expect(await container.read(alarmRescheduleFlagProvider)(), isFalse);
      expect(
        await container.read(alarmStatusCheckProvider)(),
        const AlarmPermissionStatus(),
      );
    });

    test('status equality and hash cover both flags', () {
      const a = AlarmPermissionStatus(exactOk: false);
      expect(a, const AlarmPermissionStatus(exactOk: false));
      expect(a.hashCode, const AlarmPermissionStatus(exactOk: false).hashCode);
      expect(a == const AlarmPermissionStatus(), isFalse);
      expect(
        const AlarmPermissionStatus() ==
            const AlarmPermissionStatus(fullScreenOk: false),
        isFalse,
      );
      expect(const AlarmPermissionStatus() == Object(), isFalse);
    });

    test('refresh stores what the check returns', () async {
      final container = ProviderContainer(
        overrides: [
          alarmStatusCheckProvider.overrideWithValue(
            () async => const AlarmPermissionStatus(fullScreenOk: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(alarmPermissionStatusProvider).fullScreenOk, true);
      final next = await container
          .read(alarmPermissionStatusProvider.notifier)
          .refresh();
      expect(next.fullScreenOk, isFalse);
      expect(container.read(alarmPermissionStatusProvider), next);
    });

    test('iOS AlarmKit flag is false without the native side', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(await container.read(iosAlarmKitProvider.future), isFalse);
    });
  });
}
