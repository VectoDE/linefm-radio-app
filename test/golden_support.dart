// Shared helpers for the golden tests.
//
// Reference images depend on the platform's rasterization. They are therefore
// created only on the CI runner (see docs/DEVELOPMENT.md, "Goldens
// aktualisieren"). Outside CI the tests run through (layout, no
// exceptions) but compare no pixels, so that a local run does not
// turn red falsely. `GOLDENS=1` forces the comparison locally too.
import 'dart:convert' show json;
import 'dart:io' show Platform;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Whether reference images are compared (CI or `GOLDENS=1`).
bool get goldensActive =>
    Platform.environment['GITHUB_ACTIONS'] == 'true' ||
    Platform.environment['GOLDENS'] == '1';

/// Replaces the comparer with one that always passes as long as
/// [goldensActive] is false. With `--update-goldens` the real
/// comparer kept so that images can also be written locally.
void configureGoldenComparator() {
  if (goldensActive || autoUpdateGoldenFiles) return;
  goldenFileComparator = _SkippingComparator();
  debugPrint(
    'Golden comparison skipped: reference images apply only on the '
    'CI runner (GITHUB_ACTIONS=true or GOLDENS=1).',
  );
}

class _SkippingComparator extends GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async => true;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {}
}

/// Loads all bundled fonts from the font manifest (not the
/// test font Ahem) so that goldens show real text and real icons:
/// Poppins, Syncopate, Font Awesome and the Material icons.
Future<void> loadAppFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Call in `setUpAll`: load fonts, set the comparer.
Future<void> prepareGoldens() async {
  await loadAppFonts();
  configureGoldenComparator();
}

/// Waits real time so that asynchronously decoded images (station logos) are
/// loaded and faded in before the comparison. Fixed number of rounds instead of a
/// loop until "done": the result does not depend on chance.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Fixed window size at pixel ratio 1.
void useGoldenSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Suppresses the pure debug warning about the localization delegates
/// (material_ui and Cupertino collide, see P01 report 2).
void ignoreDelegateWarning() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('localization delegates')) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

/// App frame for pure widget goldens: theme, German, fixed localization.
Widget goldenApp({required Brightness brightness, required Widget child}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildLinefmTheme(brightness),
      locale: const Locale('de'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

/// Name of the variant in the file name: `dark` or `light`.
String variant(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';
