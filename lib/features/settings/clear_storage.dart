import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/consent/cast_consent.dart';
import 'package:linefm_radio/features/consent/google_consent.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/features/stations/favorite_stations.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';

/// "Clear storage" (like `clearAppStorage` of the web app): removes all
/// local data including the storage confirmation and revokes the telemetry
/// consent and (web) the consents "Reach measurement with Google" and "Reviews from Trustpilot". Afterwards the storage notice appears again. Only
/// "Load covers: off" stays (privacy preference).
///
/// The running playback and the chosen station stay untouched.
Future<void> clearAppStorage(WidgetRef ref) async {
  // First, so its now empty snapshot is removed with everything else.
  ref.read(nowPlayingRepositoryProvider).forgetRestored();
  await ref.read(prefsProvider).clearAll();
  await CoverImage.diskCache?.clear();
  await ref.read(telemetryProvider).setConsent(value: false);
  await ref.read(alarmCoordinatorProvider).rescheduleAll(const []);
  // Last: if Google was already loaded, web/analytics.js and
  // web/cast.js reload the page.
  ref.read(castConsentProvider.notifier).reset();
  ref.read(googleConsentProvider.notifier).reset();
  ref.read(trustpilotConsentProvider.notifier).reset();
  ref
    ..invalidate(settingsProvider)
    ..invalidate(favoritesProvider)
    ..invalidate(favoriteStationsProvider)
    ..invalidate(alarmProvider)
    ..invalidate(storageConsentProvider)
    ..invalidate(telemetryConsentProvider);
}
