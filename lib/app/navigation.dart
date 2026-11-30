import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Areas of the app. The shell itself shows stations, player, history,
/// favorites and settings; alarm and legal are separate routes (`openAlarm`,
/// `openLegal`) that the shell opens when someone navigates there.
enum AppScreen {
  stations,
  player,
  history,
  favorites,
  settings,
  alarm,
  legal;

  /// Shown as content in the shell (instead of as its own route).
  bool get isShellScreen => index <= AppScreen.settings.index;

  /// Name for `screen_<name>`. History and favorites report themselves.
  String get telemetryName => name;
}

class NavigationNotifier extends Notifier<AppScreen> {
  @override
  AppScreen build() => AppScreen.stations;

  void go(AppScreen screen) => state = screen;

  /// Back (Android back, Esc): from any area to the stations.
  /// `false` if the stations are already open (the app may close).
  bool back() {
    if (state == AppScreen.stations) return false;
    state = AppScreen.stations;
    return true;
  }
}

/// Settings row to focus when the settings open from a link elsewhere (for
/// example "Preload streams…" in the storage notice). Cleared once used.
class SettingsFocusNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String row) => state = row;

  void clear() => state = null;
}

final settingsFocusProvider = NotifierProvider<SettingsFocusNotifier, String?>(
  SettingsFocusNotifier.new,
);

/// Row key of the "preload streams" switch.
const String preloadStreamsRow = 'preload-streams';
