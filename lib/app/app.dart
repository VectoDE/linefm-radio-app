import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/document_lang.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/app/shell.dart';
import 'package:linefm_radio/app/stations_provider.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/alarm/alarm_bootstrap.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/stations/station_unavailable_notice.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/platform/desktop/desktop_host.dart';
import 'package:linefm_radio/platform/television_focus.dart';
import 'package:linefm_radio/platform/web_routes.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect.dart';
import 'package:linefm_radio/services/share/share_feedback.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:linefm_radio/ui/widgets/focus_scroll_into_view.dart';
import 'package:linefm_radio/ui/widgets/lifecycle_ticker_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Language from `?lang=de|en` (web, hreflang variants), otherwise `null`
/// (system language).
Locale? localeFromQuery(Uri uri) => switch (uri.queryParameters['lang']) {
  'de' => const Locale('de'),
  'en' => const Locale('en'),
  _ => null,
};

/// German stays German, everything else falls back to English.
Locale resolveAppLocale(Locale? locale) =>
    locale?.languageCode == 'de' ? const Locale('de') : const Locale('en');

/// UI language, in order of precedence (highest first):
///
/// 1. choice in the settings during this session ([urlLocale] is already
///    discarded then),
/// 2. `?lang=de|en` of the launch URL (web, hreflang variants),
/// 3. saved choice in the settings,
/// 4. `null`: system language, falling back to English ([resolveAppLocale]).
Locale? chooseLocale({Locale? urlLocale, required AppLanguage language}) {
  if (urlLocale != null) return urlLocale;
  final code = language.code;
  return code == null ? null : Locale(code);
}

/// App root: light/dark/system theme from the settings, language (setting,
/// `?lang=` on the web, otherwise system; see [chooseLocale]), loading screen
/// and consent dialog around the shell.
class LinefmApp extends ConsumerStatefulWidget {
  const LinefmApp({super.key, this.launchUri});

  /// Launch URL (web: `Uri.base`), for `?lang=`.
  final Uri? launchUri;

  @override
  ConsumerState<LinefmApp> createState() => _LinefmAppState();
}

class _LinefmAppState extends ConsumerState<LinefmApp> {
  /// `?lang=` of the launch URL; dropped as soon as the user picks a language
  /// in the settings, so the choice takes effect at once.
  Locale? _urlLocale;

  final TelevisionModalFocus _tvModalFocus = TelevisionModalFocus();

  @override
  void initState() {
    super.initState();
    final uri = widget.launchUri ?? (kIsWeb ? Uri.base : null);
    _urlLocale = uri == null ? null : localeFromQuery(uri);
    appLanguageOverride = ref.read(settingsProvider).language.code;
  }

  @override
  Widget build(BuildContext context) {
    // Warm up the stream hosts once the privacy notice is confirmed.
    ref.watch(streamPreconnectProvider);
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final language = ref.watch(settingsProvider.select((s) => s.language));
    ref.listen(settingsProvider.select((s) => s.language), (previous, next) {
      appLanguageOverride = next.code;
      if (previous == null || previous == next) return;
      if (_urlLocale != null) setState(() => _urlLocale = null);
      // Notification texts of scheduled alarms are built when scheduling:
      // reschedule so they carry the new language.
      unawaited(
        ref
            .read(alarmCoordinatorProvider)
            .rescheduleAll(ref.read(alarmProvider)),
      );
    });
    // Cover cache size: applies at once, a lower limit trims the cache.
    ref.listen(settingsProvider.select((s) => s.coverCacheLimit), (_, next) {
      unawaited(CoverImage.diskCache?.setMaxBytes(next.bytes));
    });
    // Reloaded station list: reschedule alarms so the notification text and
    // link replace a removed station with the substitute the alarm plays
    // when it rings.
    ref.listen(stationsCatalogProvider, (previous, next) {
      if (previous == null) return;
      unawaited(
        ref
            .read(alarmCoordinatorProvider)
            .rescheduleAll(ref.read(alarmProvider)),
      );
    });
    final television = ref.watch(platformInfoProvider).isTelevision;
    // A TV has no touch screen: the focus ring must always show. Remote keys
    // on the emulator and on real boxes left the automatic mode on "touch",
    // so the focus moved but nothing was drawn and the D-pad looked dead.
    FocusManager.instance.highlightStrategy = television
        ? FocusHighlightStrategy.alwaysTraditional
        : FocusHighlightStrategy.automatic;
    final forced = chooseLocale(urlLocale: _urlLocale, language: language);
    return MaterialApp(
      navigatorObservers: television
          ? <NavigatorObserver>[_tvModalFocus]
          : const <NavigatorObserver>[],
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildLinefmTheme(Brightness.light, television: television),
      darkTheme: buildLinefmTheme(Brightness.dark, television: television),
      themeMode: switch (themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      locale: forced,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (locale, supported) {
        final resolved = resolveAppLocale(locale);
        setDocumentLang(resolved.languageCode);
        return resolved;
      },
      builder: (context, child) => LifecycleTickerMode(
        child: FocusScrollIntoView(
          child: DesktopHost(
            child: AlarmBootstrap(
              child: ShareFeedbackListener(
                child: StationUnavailableNotice(
                  child: LoaderGate(child: child ?? const SizedBox.shrink()),
                ),
              ),
            ),
          ),
        ),
      ),
      home: const WebRouteSync(child: TelemetryConsentGate(child: AppShell())),
    );
  }
}
