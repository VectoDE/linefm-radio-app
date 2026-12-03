import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/platform/deep_links.dart'
    show androidDeepLinkChannel;

/// Asks the Android host whether the app runs on a TV (UI mode television)
/// and stores the answer in [PlatformInfo.televisionDetected]. Everywhere
/// else the answer is no and nothing is asked. A failing call counts as no.
Future<bool> detectTelevision({
  MethodChannel channel = androidDeepLinkChannel,
  bool? android,
}) async {
  final onAndroid =
      android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  if (!onAndroid) return PlatformInfo.televisionDetected = false;
  try {
    return PlatformInfo.televisionDetected =
        await channel.invokeMethod<bool>('isTelevision') ?? false;
  } on Object catch (error) {
    logInfo('television detection failed: $error');
    return PlatformInfo.televisionDetected = false;
  }
}
