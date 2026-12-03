import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';
import 'package:linefm_radio/services/audio/native_audio_init_io.dart'
    if (dart.library.js_interop) 'package:linefm_radio/services/audio/native_audio_init_web.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';

/// Channel ID of the Android playback notification.
const String audioNotificationChannelId = 'de.linefm.app.audio';

/// MPRIS name on Linux (packaging/flathub, packaging/snap).
const String mprisName = 'linefm_radio';

bool get _isLinux => !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

/// Monochrome status bar icon (Android resource from P05).
const String audioNotificationIcon = 'drawable/ic_stat_linefm';

/// Keeps the desktop media bridge (Windows SMTC) alive.
Object? _desktopMediaControls;

/// Starts the audio service with [config] (the real one by default).
typedef AudioServiceStarter = Future<LinefmAudioHandler> Function(
  AudioServiceConfig config,
);

Future<LinefmAudioHandler> _startAudioService(AudioServiceConfig config) =>
    AudioService.init<LinefmAudioHandler>(
      builder: LinefmAudioHandler.new,
      config: config,
    );

/// Initializes the audio backend (media_kit on Windows/Linux,
/// AudioService.init, audio session, Windows SMTC) and returns the service
/// for the ProviderScope.
///
/// [initBackend], [startService] and [attachControls] are seams for tests;
/// they default to the real platform integration.
Future<PlaybackService> initAudio({
  void Function() initBackend = initNativeAudioBackend,
  AudioServiceStarter startService = _startAudioService,
  Future<Object?> Function(AudioHandler handler) attachControls =
      attachDesktopMediaControls,
}) async {
  initBackend();

  LinefmAudioHandler handler;
  try {
    handler = await startService(
      AudioServiceConfig(
        // On Linux audio_service_mpris builds the MPRIS name from this
        // (org.mpris.MediaPlayer2.<ID>.instance<PID>) and the display in the
        // media widget; Flatpak --own-name and the Snap slot expect
        // "linefm_radio".
        androidNotificationChannelId: _isLinux
            ? mprisName
            : audioNotificationChannelId,
        androidNotificationChannelName: _isLinux
            ? 'LINEFM Radio'
            : _channelName(),
        androidNotificationIcon: audioNotificationIcon,
        androidNotificationOngoing: true,
        notificationColor: LinefmPalette.ink,
        // Live radio: no skipping forward/back by time jump.
        fastForwardInterval: const Duration(seconds: 1),
        rewindInterval: const Duration(seconds: 1),
        androidBrowsableRootExtras: BrowseTree.rootExtras,
      ),
    );
  } on Object catch (e) {
    // Keep playing without system integration instead of not at all.
    logInfo('AudioService.init failed: $e');
    handler = LinefmAudioHandler();
  }

  try {
    await handler.initSession();
  } on Object catch (e) {
    logInfo('Audio session not configured: $e');
  }

  _desktopMediaControls ??= await attachControls(handler);
  return handler;
}

/// Channel name of the playback notification from the ARB.
String _channelName() => systemLocalizations().notificationChannelName;
