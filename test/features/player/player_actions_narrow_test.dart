import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/player/player_strings.dart';
import 'package:linefm_radio/features/player/player_view.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../golden_support.dart';

const _cast = ValueKey<String>('cast-slot');

Future<void> _pump(WidgetTester tester, double width, double scale) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  void noop() {}
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLinefmTheme(Brightness.dark),
      locale: const Locale('de'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: Builder(
          builder: (context) => PlayerView(
            data: PlayerViewData(
              station: stationsCatalog[0],
              track: const Track(artist: 'James Hype', title: 'Ferrari'),
              status: PlayerStatus.playing,
            ),
            strings: PlayerStrings.of(AppLocalizations.of(context)),
            onTogglePlayback: noop,
            onShuffle: noop,
            onToggleFavorite: noop,
            onShare: noop,
            onOpenMusicLinks: noop,
            onNextStation: noop,
            onPreviousStation: noop,
            onSleepTimer: noop,
            castSlot: const SizedBox.square(key: _cast, dimension: 48),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadAppFonts);

  for (final width in <double>[320, 360]) {
    testWidgets('$width dp: all secondary actions on one line', (tester) async {
      await _pump(tester, width, 1);
      final share = tester.getCenter(find.bySemanticsLabel('Song teilen'));
      expect(tester.getCenter(find.byKey(_cast)).dy, share.dy);
      expect(
        tester.getCenter(find.bySemanticsLabel('Song öffnen').first).dy,
        share.dy,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('200 % text: the pill turns into a labelled icon button', (
    tester,
  ) async {
    await _pump(tester, 390, 2);
    expect(
      find.byKey(const ValueKey<String>('open-song-icon')),
      findsOneWidget,
    );
    expect(find.text('Song öffnen'), findsNothing);
    expect(find.bySemanticsLabel('Song öffnen'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide enough: the labelled pill stays', (tester) async {
    await _pump(tester, 600, 1);
    expect(find.text('Song öffnen'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('open-song-icon')), findsNothing);
  });
}
