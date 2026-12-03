import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';

/// Texts of the system notification of the alarm (Android service and iOS
/// notification run outside the widget tree, hence without BuildContext).
/// The source is the ARB files: `alarmNotificationTitle`,
/// `alarmDismiss`, `alarmSnooze`, `alarmNotificationBody`, `alarmRadioButton`. Follows the
/// system language: German, otherwise English.
class AlarmTexts {
  const AlarmTexts({
    required this.title,
    required this.stopButton,
    required this.snoozeButton,
    required this._body,
    this.radioButton = 'Radio',
  });

  factory AlarmTexts.fromLocalizations(AppLocalizations l10n) => AlarmTexts(
    title: l10n.alarmNotificationTitle,
    stopButton: l10n.alarmDismiss,
    snoozeButton: l10n.alarmSnooze,
    body: l10n.alarmNotificationBody,
    radioButton: l10n.alarmRadioButton,
  );

  factory AlarmTexts.forLanguage(String languageCode) =>
      AlarmTexts.fromLocalizations(systemLocalizations(languageCode));

  factory AlarmTexts.system() =>
      AlarmTexts.fromLocalizations(systemLocalizations());

  static final AlarmTexts german = AlarmTexts.forLanguage('de');

  static final AlarmTexts english = AlarmTexts.forLanguage('en');

  final String title;
  final String stopButton;
  final String snoozeButton;

  /// Button of the iOS AlarmKit alarm that opens the app and starts the
  /// station.
  final String radioButton;
  final String Function(String stationName) _body;

  String body(String stationName) => _body(stationName);
}
