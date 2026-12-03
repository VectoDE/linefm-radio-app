import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/airplay_button.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import '../support/test_doubles.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final viewCalls = <String>[];

  setUp(() {
    viewCalls.clear();
    // Platform views: the engine side only acknowledges creation.
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      viewCalls.add(call.method);
      return call.method == 'create' ? 0 : null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger
      ..setMockMethodCallHandler(airPlayChannel, null)
      ..setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  void answer(Future<Object?> Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(airPlayChannel, handler);

  group('airPlayAvailable', () {
    test('other platforms never ask', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer((_) async => true);
      expect(await airPlayAvailable(), isFalse);
    });

    test('a null answer counts as unavailable', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) async => null);
      expect(await airPlayAvailable(), isFalse);
    });

    test('a native error counts as unavailable', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      answer((_) async => throw PlatformException(code: 'broken'));
      expect(await airPlayAvailable(), isFalse);
    });

    test('a missing native side counts as unavailable', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(await airPlayAvailable(), isFalse);
    });

    test('ready picker on iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((call) async => call.method == 'isAvailable');
      expect(await airPlayAvailable(), isTrue);
    });
  });

  group('AirPlayButton', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...noopServiceOverrides(),
            prefsProvider.overrideWithValue(InMemoryPrefsStore()),
            ...offlineDataOverrides(),
          ],
          child: MaterialApp(
            theme: buildLinefmTheme(Brightness.dark),
            locale: const Locale('de'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: Center(child: AirPlayButton())),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('other platforms: empty', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      answer((_) async => true);
      await pump(tester);
      expect(find.byType(Semantics), findsWidgets);
      expect(find.bySemanticsLabel('AirPlay'), findsNothing);
      expect(find.byType(UiKitView), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('no picker ready: empty', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) async => false);
      await pump(tester);
      expect(find.byType(UiKitView), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('iOS: route picker as UiKitView with the station colors', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      answer((_) async => true);
      await pump(tester);
      final view = tester.widget<UiKitView>(find.byType(UiKitView));
      expect(view.viewType, airPlayViewType);
      final params = view.creationParams! as Map<String, Object?>;
      expect(
        params.keys,
        containsAll(<String>['tintColor', 'activeTintColor']),
      );
      final label = AppLocalizations.of(
        tester.element(find.byType(AirPlayButton)),
      ).airplayButton;
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(
        tester.getSize(find.byType(AirPlayButton)).shortestSide,
        greaterThanOrEqualTo(44),
      );
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('macOS: route picker as AppKitView', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      answer((_) async => true);
      await pump(tester);
      final view = tester.widget<AppKitView>(find.byType(AppKitView));
      expect(view.viewType, airPlayViewType);
      expect(find.byType(UiKitView), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
