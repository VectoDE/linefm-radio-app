import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import 'app_host.dart';

const _noAutoplay = AppSettings(autoplay: false);

Set<String> _keys(String file) {
  final map = jsonDecode(
    File('lib/l10n/$file').readAsStringSync(),
  ) as Map<String, dynamic>;
  return map.keys.where((k) => !k.startsWith('@')).toSet();
}

Future<void> _openSettings(WidgetTester tester, AppHost host) async {
  useSize(tester, 600, 2600);
  await pumpApp(tester, host, uri: Uri.parse('https://app.linefm.de/'));
  host.container.read(navigationProvider.notifier).go(AppScreen.settings);
  await settleApp(tester);
  expect(find.byType(SettingsScreen), findsOneWidget);
}

void main() {
  tearDown(() => appLanguageOverride = null);

  group('ARB files', () {
    test('German and English have the same keys', () {
      final de = _keys('app_de.arb');
      final en = _keys('app_en.arb');
      expect(de.difference(en), isEmpty, reason: 'missing in app_en.arb');
      expect(en.difference(de), isEmpty, reason: 'missing in app_de.arb');
    });

    test('placeholders match in both languages', () {
      final de = jsonDecode(
        File('lib/l10n/app_de.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final en = jsonDecode(
        File('lib/l10n/app_en.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final placeholder = RegExp(r'\{(\w+)\s*[,}]');
      for (final key in _keys('app_de.arb')) {
        final a = placeholder
            .allMatches('${de[key]}')
            .map((m) => m.group(1))
            .toSet();
        final b = placeholder
            .allMatches('${en[key]}')
            .map((m) => m.group(1))
            .toSet();
        expect(b, a, reason: 'placeholders in $key');
      }
    });
  });

  group('language choice (model)', () {
    test('default is system language; JSON round trip and typos', () {
      expect(const AppSettings().language, AppLanguage.system);
      final en = const AppSettings().copyWith(language: AppLanguage.en);
      expect(AppSettings.fromJson(en.toJson()).language, AppLanguage.en);
      expect(
        AppSettings.fromJson(<String, Object?>{'language': 'fr'}).language,
        AppLanguage.system,
      );
      expect(
        AppSettings.fromJson(<String, Object?>{'language': 7}).language,
        AppLanguage.system,
      );
      expect(AppSettings.fromJson(null).language, AppLanguage.system);
    });

    test('precedence: URL before choice before system', () {
      expect(
        chooseLocale(urlLocale: const Locale('de'), language: AppLanguage.en),
        const Locale('de'),
      );
      expect(chooseLocale(language: AppLanguage.en), const Locale('en'));
      expect(chooseLocale(language: AppLanguage.de), const Locale('de'));
      expect(chooseLocale(language: AppLanguage.system), isNull);
    });

    test('choice survives provider restart, clearing resets it', () {
      final prefs = InMemoryPrefsStore();
      ProviderContainer open() => ProviderContainer(
        overrides: [
          ...noopServiceOverrides(),
          prefsProvider.overrideWithValue(prefs),
        ],
      );

      final first = open();
      first
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(language: AppLanguage.en));
      expect(first.read(settingsProvider).language, AppLanguage.en);
      first.dispose();

      final second = open();
      expect(second.read(settingsProvider).language, AppLanguage.en);

      // "Clear storage": back to the system language.
      prefs.clearAll();
      second.invalidate(settingsProvider);
      expect(second.read(settingsProvider).language, AppLanguage.system);
      second.dispose();
    });

    test('texts without BuildContext follow the chosen language', () {
      appLanguageOverride = 'de';
      expect(systemLocalizations().settingsTitle, 'Einstellungen');
      appLanguageOverride = 'en';
      expect(systemLocalizations().settingsTitle, 'Settings');
      appLanguageOverride = 'fr';
      expect(appLanguageOverride, isNull);
    });
  });

  group('language choice (app)', () {
    testWidgets('system language German, English and fallback English', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.platformDispatcher.localesTestValue = const <Locale>[
        Locale('de', 'AT'),
      ];
      var host = AppHost(settings: _noAutoplay);
      await _openSettings(tester, host);
      expect(find.text('Sprache'), findsOneWidget);
      await disposeApp(tester, host);

      tester.platformDispatcher.localesTestValue = const <Locale>[
        Locale('fr', 'FR'),
      ];
      host = AppHost(settings: _noAutoplay);
      await _openSettings(tester, host);
      expect(find.text('Language'), findsOneWidget);
      await disposeApp(tester, host);
    });

    testWidgets(
      'switch takes effect immediately, even against ?lang= in the URL',
      (tester) async {
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
        final host = AppHost(settings: _noAutoplay);
        useSize(tester, 600, 2600);
        // The address demands German: it beats the system language.
        await pumpApp(tester, host);
        host.container.read(navigationProvider.notifier).go(AppScreen.settings);
        await settleApp(tester);
        expect(find.text('Sprache'), findsOneWidget);

        await tester.tap(find.text('English'));
        await settleApp(tester);
        expect(find.text('Language'), findsOneWidget);
        expect(host.container.read(settingsProvider).language, AppLanguage.en);
        expect(appLanguageOverride, 'en');
        // Saved.
        expect(host.prefs.readSettings().language, AppLanguage.en);

        await tester.tap(find.text('Deutsch'));
        await settleApp(tester);
        expect(find.text('Sprache'), findsOneWidget);
        expect(appLanguageOverride, 'de');

        await tester.tap(find.text('Systemsprache'));
        await settleApp(tester);
        // The system language of the test environment is English.
        expect(find.text('Language'), findsOneWidget);
        expect(appLanguageOverride, isNull);
        await disposeApp(tester, host);
      },
    );

    testWidgets('stored choice applies at start before the system language', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      final host = AppHost(
        settings: _noAutoplay.copyWith(language: AppLanguage.de),
      );
      await _openSettings(tester, host);
      expect(find.text('Sprache'), findsOneWidget);
      await disposeApp(tester, host);
    });

    testWidgets('semantics: buttons with selection state, proper names', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      final host = AppHost(
        settings: _noAutoplay.copyWith(language: AppLanguage.en),
      );
      await _openSettings(tester, host);

      SemanticsNode button(String label) => find.semantics
          .byPredicate((n) => n.label == label && n.flagsCollection.isButton)
          .evaluate()
          .single;
      expect(button('English').flagsCollection.isSelected, Tristate.isTrue);
      expect(button('Deutsch').flagsCollection.isSelected, Tristate.isFalse);
      expect(
        button('System language').flagsCollection.isSelected,
        Tristate.isFalse,
      );
      expect(
        find.semantics
            .byPredicate(
              (n) => n.label == 'Language' && n.flagsCollection.isHeader,
            )
            .evaluate(),
        isNotEmpty,
      );
      await disposeApp(tester, host);
      handle.dispose();
    });
  });

  group('navigation keeps the same width when switching language', () {
    for (final width in <double>[1280, 1600]) {
      testWidgets('side rail at $width dp: German = English', (tester) async {
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
        final host = AppHost(settings: _noAutoplay);
        useSize(tester, width, 1000);
        await pumpApp(tester, host);
        host.container.read(navigationProvider.notifier).go(AppScreen.settings);
        await settleApp(tester);
        final rail = find.byKey(const ValueKey<String>('shell-rail'));
        expect(rail, findsOneWidget);
        expect(find.text('Sprache'), findsOneWidget);
        final de = tester.getSize(rail).width;
        final railDe = tester.getSize(find.byType(NavigationRail)).width;

        await tester.tap(find.text('English'));
        await settleApp(tester);
        expect(find.text('Language'), findsOneWidget);
        final en = tester.getSize(rail).width;
        final railEn = tester.getSize(find.byType(NavigationRail)).width;

        expect(en, de);
        expect(railEn, railDe);
        expect(de, LinefmMetrics.railWidth);
        // The long label stays complete for the screen reader.
        await tester.tap(find.text('Deutsch'));
        await settleApp(tester);
        expect(
          find.descendant(of: rail, matching: find.text('FAVORITEN')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await disposeApp(tester, host);
      });
    }

    testWidgets('bottom bar at 390 dp: switch without a jump', (tester) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
      final host = AppHost(settings: _noAutoplay);
      useSize(tester, 390, 2600);
      await pumpApp(tester, host);
      host.container.read(navigationProvider.notifier).go(AppScreen.settings);
      await settleApp(tester);
      final bar = find.byKey(const ValueKey<String>('shell-bottom-nav'));
      expect(bar, findsOneWidget);
      expect(find.text('Sprache'), findsOneWidget);
      final de = tester.getRect(bar);

      await tester.ensureVisible(find.text('English'));
      await tester.tap(find.text('English'));
      await settleApp(tester);
      expect(find.text('Language'), findsOneWidget);
      expect(tester.getRect(bar), de);

      await tester.tap(find.text('Deutsch'));
      await settleApp(tester);
      expect(tester.getRect(bar), de);
      expect(tester.takeException(), isNull);
      await disposeApp(tester, host);
    });
  });
}
