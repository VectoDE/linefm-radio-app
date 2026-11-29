import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

void main() {
  group('storage notice: link to the preload streams opt-in', () {
    testWidgets('no choice in the notice, the link opens the settings', (
      tester,
    ) async {
      final host = FeatureHost(platform: web);
      late WidgetRef ref;
      await tester.pumpWidget(
        host.app(
          Consumer(
            builder: (context, r, _) {
              ref = r;
              return const StorageNotice();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      final link = find.byKey(const ValueKey<String>('storage-notice-preload'));
      expect(find.text('Streams vorladen…'), findsOneWidget);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(44));
      expect(tester.getSemantics(link).flagsCollection.isLink, isTrue);

      await tester.tap(find.text('Verstanden'));
      await tester.pumpAndSettle();
      expect(host.prefs.readSettings().preloadStreams, isFalse);
      expect(ref.read(settingsProvider).preloadStreams, isFalse);
    });

    testWidgets('link requests focus on the switch and opens settings', (
      tester,
    ) async {
      final host = FeatureHost(platform: web);
      late WidgetRef ref;
      await tester.pumpWidget(
        host.app(
          Consumer(
            builder: (context, r, _) {
              ref = r;
              return const StorageNotice();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Streams vorladen…'));
      await tester.pump();
      expect(ref.read(navigationProvider), AppScreen.settings);
      expect(ref.read(settingsFocusProvider), preloadStreamsRow);
      expect(ref.read(settingsProvider).preloadStreams, isFalse);
    });

    testWidgets('320 dp at text scale 2.0: no overflow, link reachable', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 700),
            textScaler: TextScaler.linear(2),
          ),
          child: host.app(const SingleChildScrollView(child: StorageNotice())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final link = find.byKey(const ValueKey<String>('storage-notice-preload'));
      expect(link, findsOneWidget);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(44));
      expect(tester.getRect(link).right, lessThanOrEqualTo(320));
    });
  });
}
