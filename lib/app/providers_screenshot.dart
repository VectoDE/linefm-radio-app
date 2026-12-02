part of 'providers.dart';

// ------------------------------------------------------ Screenshot mode

/// Language of the screenshot demo data: the language chosen in the
/// settings, otherwise the system language; German stays German, everything
/// else is English.
String screenshotLanguage(Ref ref) {
  final chosen = ref.watch(settingsProvider.select((s) => s.language)).code;
  final code =
      chosen ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  return code == 'de' ? 'de' : 'en';
}

/// Demo data engine for builds with `SCREENSHOT_MODE=true`, see
/// [ScreenshotNowPlayingRepository].
NowPlayingRepository screenshotNowPlayingRepository(Ref ref) {
  final demo = ScreenshotNowPlayingRepository(
    languageCode: screenshotLanguage(ref),
  );
  bindNowPlayingRepository(ref, demo);
  return demo;
}

/// Like [screenshotNowPlayingRepository] for one [ScreenshotScenario]
/// (loading, error, empty history); used by the capture test.
NowPlayingRepository Function(Ref ref) screenshotRepositoryFor(
  ScreenshotScenario scenario,
) => (ref) {
  final demo = ScreenshotNowPlayingRepository(
    languageCode: screenshotLanguage(ref),
    scenario: scenario,
  );
  bindNowPlayingRepository(ref, demo);
  return demo;
};
