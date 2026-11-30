import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform for platform-dependent texts and rows (web wording,
/// tray desktop only, alarm notices). Tests override the provider.
@immutable
class PlatformInfo {
  const PlatformInfo({required this.isWeb, required this.platform});

  factory PlatformInfo.current() =>
      PlatformInfo(isWeb: kIsWeb, platform: defaultTargetPlatform);

  final bool isWeb;
  final TargetPlatform platform;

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
