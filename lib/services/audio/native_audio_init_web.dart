/// Web: HTML audio via just_audio_web, media session via
/// audio_service_web. Nothing additional to initialize.
void initNativeAudioBackend() {}

/// The handler is intentionally typed as [Object] so this web stub does
/// not need to import the Flutter audio_service package; the IO variant
/// keeps the concrete handler type.
Future<Object?> attachDesktopMediaControls(Object handler) async => null;
