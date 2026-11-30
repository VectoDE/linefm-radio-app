import 'dart:ui' show Locale;

import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';

/// Texts for the tray menu and mini window. The tray menu is built before the
/// first widget, hence without a BuildContext: language as in the app
/// (German stays German, everything else is English).
class DesktopStrings {
  DesktopStrings._(this.l10n, {required this.german});

  factory DesktopStrings.forLocale(Locale locale) {
    final german = locale.languageCode == 'de';
    return DesktopStrings._(
      lookupAppLocalizations(Locale(german ? 'de' : 'en')),
      german: german,
    );
  }

  factory DesktopStrings.system() =>
      DesktopStrings.forLocale(effectiveSystemLocale());

  final AppLocalizations l10n;
  final bool german;

  String get alwaysOnTop => l10n.trayAlwaysOnTop;
}
