// Captures the screens of the app in the screenshot mode: stations, player,
// history, favourites (filled and empty), settings, alarm and legal, in light and
// dark and in German and English.
//
// Only for the capture builds of .github/workflows/screenshots.yml:
//   flutter test integration_test/screenshots_test.dart -d windows \
//     --dart-define=SCREENSHOT_MODE=true --dart-define=SHOT_PLATFORM=windows \
//     --dart-define=SHOT_OUT=<folder>
// Android and iOS run through `flutter drive` with test_driver/screenshots_driver.dart,
// which writes the files; desktop writes them itself.
//
// Names: <SHOT_PLATFORM>/<surface>__<state>__<theme>__<lang>.png (tool/screenshots).
// The demo data of the screenshot mode replaces the live data, so no image shows
// third-party titles or covers.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:material_ui/material_ui.dart';

import '../test/app/app_host.dart';

const String _out = String.fromEnvironment('SHOT_OUT');
const String _platform = String.fromEnvironment('SHOT_PLATFORM');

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
        final host = AppHost(
          settings: AppSettings(
            autoplay: false,
            themeMode: mode,
            language: language,
          ),
          nowPlaying: screenshotNowPlayingRepository,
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
        for (final (screen, surface) in const [
          (AppScreen.stations, 'stations'),
          (AppScreen.player, 'player'),
          (AppScreen.history, 'history'),
          (AppScreen.favorites, 'favorites'),
          (AppScreen.settings, 'settings'),
          (AppScreen.alarm, 'alarm'),
          (AppScreen.legal, 'legal'),
        ]) {
          nav.go(screen);
          await shoot(surface, 'default');
        }

        // Empty favourites: remove the demo favourites one by one.
        nav.go(AppScreen.favorites);
        final favorites = host.container.read(favoritesProvider.notifier);
        for (final favorite
            in host.container.read(favoritesProvider).toList()) {
          favorites.remove(favorite.key);
        }
        await shoot('favorites', 'empty');

        await tester.pumpWidget(const SizedBox.shrink());
        host.container.dispose();
      }
    }
  });
}

Future<void> _writeDesktop(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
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
