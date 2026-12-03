import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/consent/cast_consent.dart';
import 'package:linefm_radio/features/consent/google_consent.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/analytics/google_analytics_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';

import '../services/cast/browser_cast_helpers.dart';
import 'feature_host.dart';

class _GoogleBridge implements GoogleAnalyticsBridge {
  @override
  bool? decision;

  @override
  void configure({required String gtmId, required String ga4Id}) {}

  @override
  void grant() => decision = true;

  @override
  void deny() => decision = false;

  @override
  void reset() => decision = null;
}

class _TrustBridge implements TrustpilotBridge {
  @override
  bool? decision;

  @override
  void grant() => decision = true;

  @override
  void deny() => decision = false;

  @override
  void reset() => decision = null;

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => const SizedBox.shrink();
}

/// Platform specific rows and choices of the settings screen, with the
/// effect each control has on the stored settings.
void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)));

  Future<void> show(WidgetTester tester, FeatureHost host) async {
    useSize(tester, 420, 4000);
    await tester.pumpWidget(host.app(const SettingsScreen()));
    await tester.pump();
  }

  Future<void> tapRow(WidgetTester tester, String title) async {
    final finder = find.text(title);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  testWidgets('web: web wording, preload and shortcuts switches', (
    tester,
  ) async {
    final host = FeatureHost(
      platform: const PlatformInfo(isWeb: true, platform: TargetPlatform.linux),
    );
    await show(tester, host);
    expect(find.text(de.settingVolumeBodyWeb), findsOneWidget);
    expect(find.text(de.settingAutoplayBodyWeb), findsOneWidget);
    expect(find.text(de.settingTrayTitle), findsNothing);
    await tapRow(tester, de.preloadStreamsTitle);
    await tapRow(tester, de.settingShortcutsTitle);
    final settings = containerOf(tester).read(settingsProvider);
    expect(settings.preloadStreams, isNot(const AppSettings().preloadStreams));
    expect(
      settings.keyboardShortcuts,
      isNot(const AppSettings().keyboardShortcuts),
    );
  });

  testWidgets('desktop: tray switch is stored, native wording', (tester) async {
    final host = FeatureHost(
      platform: const PlatformInfo(
        isWeb: false,
        platform: TargetPlatform.windows,
      ),
    );
    await show(tester, host);
    expect(find.text(de.settingVolumeBodyDevice), findsOneWidget);
    expect(find.text(de.preloadStreamsTitle), findsNothing);
    await tapRow(tester, de.settingTrayTitle);
    expect(containerOf(tester).read(settingsProvider).closeToTray, isFalse);
    await tapRow(tester, de.settingShortcutsTitle);
    expect(
      containerOf(tester).read(settingsProvider).keyboardShortcuts,
      isFalse,
    );
  });

  testWidgets('toggling marquee, volume, autoplay and artwork is stored', (
    tester,
  ) async {
    await show(tester, FeatureHost());
    for (final title in <String>[
      de.settingMarqueeTitle,
      de.settingVolumeTitle,
      de.settingAutoplayTitle,
      de.settingArtworkTitle,
    ]) {
      await tapRow(tester, title);
    }
    final s = containerOf(tester).read(settingsProvider);
    expect(<bool>[
      s.marquee,
      s.rememberVolume,
      s.autoplay,
      s.loadArtwork,
    ], everyElement(isFalse));
  });

  testWidgets('theme, language and cover cache choices are stored', (
    tester,
  ) async {
    await show(tester, FeatureHost());
    await tapRow(tester, de.themeLight);
    await tapRow(tester, de.languageEnglish);
    await tapRow(tester, de.coverCacheSizeMb(100));
    final s = containerOf(tester).read(settingsProvider);
    expect(s.themeMode, AppThemeMode.light);
    expect(s.language, AppLanguage.en);
    expect(s.coverCacheLimit, CoverCacheLimit.mb100);
  });

  testWidgets('telemetry, Google, Trustpilot and Cast consents switch', (
    tester,
  ) async {
    final google = _GoogleBridge();
    final trust = _TrustBridge();
    final cast = FakeBrowserCastBridge();
    final host = FeatureHost(
      config: telemetryConfig,
      extra: <Override>[
        googleAnalyticsEnabledProvider.overrideWithValue(true),
        googleAnalyticsBridgeProvider.overrideWithValue(google),
        trustpilotWidgetEnabledProvider.overrideWithValue(true),
        trustpilotBridgeProvider.overrideWithValue(trust),
        browserCastBridgeProvider.overrideWithValue(cast),
      ],
    );
    await show(tester, host);
    expect(find.text(de.settingGoogleBodyOff), findsOneWidget);
    expect(find.text(de.settingTrustpilotBodyOff), findsOneWidget);
    expect(find.text(de.settingCastBodyOff), findsOneWidget);
    for (final title in <String>[
      de.settingTelemetryTitle,
      de.settingGoogleTitle,
      de.settingTrustpilotTitle,
      de.settingCastTitle,
    ]) {
      await tapRow(tester, title);
    }
    expect(containerOf(tester).read(telemetryConsentProvider), isTrue);
    expect(google.decision, isTrue);
    expect(trust.decision, isTrue);
    expect(cast.decision, isTrue);
    expect(find.text(de.settingGoogleBodyOn), findsOneWidget);
    expect(find.text(de.settingTrustpilotBodyOn), findsOneWidget);
    expect(find.text(de.settingCastBodyOn), findsOneWidget);
    expect(find.text(de.settingTelemetryBodyOn), findsOneWidget);
  });

  testWidgets('a focus request is consumed after the first frame', (
    tester,
  ) async {
    final host = FeatureHost(
      platform: const PlatformInfo(isWeb: true, platform: TargetPlatform.linux),
    );
    useSize(tester, 420, 4000);
    await tester.pumpWidget(host.app(const SettingsScreen()));
    containerOf(tester)
        .read(settingsFocusProvider.notifier)
        .request(preloadStreamsRow);
    await tester.pump();
    await tester.pump();
    expect(containerOf(tester).read(settingsFocusProvider), isNull);
  });
}
