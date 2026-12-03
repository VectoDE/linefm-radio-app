// Captures the screens of the app in the screenshot mode: stations, player,
// history, favourites, settings, about, alarm, legal, mini player, consent dialog
// and the update notices, plus the loading, error and empty states, in light and
// dark and in German and English.
//
// Only for the capture builds of .github/workflows/screenshots.yml:
//   flutter test integration_test/screenshots_test.dart -d windows \
//     --dart-define=SCREENSHOT_MODE=true --dart-define=SHOT_PLATFORM=windows \
//     --dart-define=SHOT_OUT=<folder>
// On Linux, --dart-define=SHOT_WINDOW_SCRIPT=<path of linux_window_shot.sh> photographs the
// real window under a window manager instead (Flathub wants the native window).
// Android and iOS run through `flutter drive` with test_driver/screenshots_driver.dart,
// which writes the files; desktop writes them itself. The update notices need
// --dart-define=UPDATER_ENABLED=true (desktop capture only).
//
// Names: <SHOT_PLATFORM>/<surface>__<state>__<theme>__<lang>.png (tool/screenshots).
// The demo data of the screenshot mode replaces the live data, so no image shows
// third-party titles or covers.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:material_ui/material_ui.dart';

import '../test/app/app_host.dart';

const String _out = String.fromEnvironment('SHOT_OUT');
const String _platform = String.fromEnvironment('SHOT_PLATFORM');

/// Linux capture job: script that photographs the real window with title bar and
/// shadow (tool/screenshots/linux_window_shot.sh), absolute path.
const String _windowShot = String.fromEnvironment('SHOT_WINDOW_SCRIPT');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture every screen', (tester) async {
    expect(
      kScreenshotMode,
      isTrue,
      reason: 'needs --dart-define=SCREENSHOT_MODE=true (and no release mode)',
    );
    final mobile = Platform.isAndroid || Platform.isIOS;
    expect(
      mobile || (_out.isNotEmpty && _platform.isNotEmpty),
      isTrue,
      reason: 'desktop needs SHOT_OUT and SHOT_PLATFORM',
    );
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();

    for (final language in AppLanguage.values.where(
      (l) => l != AppLanguage.system,
    )) {
      for (final mode in const [AppThemeMode.light, AppThemeMode.dark]) {
        // One run of the app per situation of the demo data source.
        for (final scenario in ScreenshotScenario.values) {
          final host = AppHost(
            settings: AppSettings(
              autoplay: false,
              autoInstallUpdates: false,
              themeMode: mode,
              language: language,
            ),
            nowPlaying: screenshotRepositoryFor(scenario),
            extra: [updateControllerProvider.overrideWith(_ShowUpdate.new)],
          );
          final boundary = GlobalKey();
          loaderShownThisProcess = true;
          await tester.pumpWidget(
            RepaintBoundary(key: boundary, child: host.app()),
          );
          await settleApp(tester);

          Future<void> shoot(String surface, String state) async {
            await settleApp(tester);
            final name = '${surface}__${state}__${mode.name}__${language.code}';
            if (mobile) {
              await binding.takeScreenshot(name);
            } else {
              await _writeDesktop(tester, boundary, name);
            }
          }

          final nav = host.container.read(navigationProvider.notifier);
          switch (scenario) {
            case ScreenshotScenario.normal:
              await _normal(tester, host, nav, shoot);
            case ScreenshotScenario.loading:
            case ScreenshotScenario.error:
              nav.go(AppScreen.stations);
              await shoot('stations', scenario.name);
              nav.go(AppScreen.player);
              await shoot('player', scenario.name);
            case ScreenshotScenario.emptyHistory:
              nav.go(AppScreen.history);
              await shoot('history', 'empty');
          }

          await tester.pumpWidget(const SizedBox.shrink());
          host.container.dispose();
        }
      }
    }
  });
}

/// Update controller that shows whatever the capture test sets.
class _ShowUpdate extends UpdateController {
  @override
  UpdateState build() => const UpdateState(UpdatePhase.inactive);

  void show(UpdateState value) => state = value;
}

Future<void> _normal(
  WidgetTester tester,
  AppHost host,
  NavigationNotifier nav,
  Future<void> Function(String surface, String state) shoot,
) async {
  for (final (screen, surface) in const [
    (AppScreen.stations, 'stations'),
    (AppScreen.player, 'player'),
    (AppScreen.history, 'history'),
    (AppScreen.favorites, 'favorites'),
    (AppScreen.settings, 'settings'),
  ]) {
    nav.go(screen);
    await shoot(surface, 'default');
  }

  // Mini player: visible on every screen except the player.
  nav.go(AppScreen.stations);
  await shoot('mini-player', 'default');

  // About: the end of the settings.
  nav.go(AppScreen.settings);
  await tester.pump(const Duration(milliseconds: 400));
  for (var i = 0; i < 6; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await shoot('about', 'default');

  // Consent dialog (the host starts with the decision given, so ask by hand).
  nav.go(AppScreen.stations);
  await settleApp(tester);
  final context = tester.element(find.byType(Scaffold).first);
  unawaited(showTelemetryConsentDialog(context));
  await shoot('consent', 'default');
  Navigator.of(context, rootNavigator: true).pop();
  await settleApp(tester);

  // Update notices (only in builds with the updater, see UPDATER_ENABLED).
  if (kUpdaterEnabled) {
    final update =
        host.container.read(updateControllerProvider.notifier) as _ShowUpdate;
    const version = SemVer(1, 0, 0);
    update.show(
      const UpdateState(
        UpdatePhase.available,
        version: version,
        automatic: true,
      ),
    );
    await shoot('update', 'available');
    ScaffoldMessenger.of(context).clearSnackBars();
    await settleApp(tester);
    update.show(const UpdateState(UpdatePhase.ready, version: version));
    await shoot('update', 'ready');
  }

  // Empty favourites: remove the demo favourites one by one.
  nav.go(AppScreen.favorites);
  final favorites = host.container.read(favoritesProvider.notifier);
  for (final favorite in host.container.read(favoritesProvider).toList()) {
    favorites.remove(favorite.key);
  }
  await shoot('favorites', 'empty');

  // Alarm and legal open as their own routes, so they come last.
  nav.go(AppScreen.alarm);
  await shoot('alarm', 'default');
  nav.go(AppScreen.legal);
  await shoot('legal', 'default');
}

Future<void> _writeDesktop(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
  if (_windowShot.isNotEmpty) {
    final dir = Directory('$_out${Platform.pathSeparator}$_platform')
      ..createSync(recursive: true);
    final file = '${dir.path}${Platform.pathSeparator}$name.png';
    await tester.pump(const Duration(milliseconds: 200));
    final result = await tester.runAsync(
      () => Process.run('bash', [_windowShot, file]),
    );
    expect(result!.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    // ignore: avoid_print
    print('Screenshot: $file');
    return;
  }
  final context = key.currentContext;
  expect(context, isNotNull);
  final boundary = context!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final dir = Directory('$_out${Platform.pathSeparator}$_platform')
    ..createSync(recursive: true);
  File('${dir.path}${Platform.pathSeparator}$name.png')
      .writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('Screenshot: ${dir.path}${Platform.pathSeparator}$name.png');
}
