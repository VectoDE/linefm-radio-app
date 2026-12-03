import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform for platform-dependent texts and rows (web wording,
/// tray desktop only, alarm notices). Tests override the provider.
@immutable
class PlatformInfo {
  const PlatformInfo({
    required this.isWeb,
    required this.platform,
    this.isTelevision = false,
  });

  factory PlatformInfo.current() => PlatformInfo(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    isTelevision: televisionDetected,
  );

  /// Set once at startup (`detectTelevision`), before the first frame.
  static bool televisionDetected = false;

  final bool isWeb;
  final TargetPlatform platform;

  /// Android TV: operated with a remote control (D-pad), no touch.
  final bool isTelevision;

  bool get isAndroid => !isWeb && platform == TargetPlatform.android;
  bool get isIOS => !isWeb && platform == TargetPlatform.iOS;
  bool get isDesktop =>
      !isWeb &&
      (platform == TargetPlatform.windows ||
          platform == TargetPlatform.linux ||
          platform == TargetPlatform.macOS);
}

final platformInfoProvider = Provider<PlatformInfo>(
  (ref) => PlatformInfo.current(),
);
