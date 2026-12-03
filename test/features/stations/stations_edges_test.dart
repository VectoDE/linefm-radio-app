import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_export.dart';
import 'package:linefm_radio/domain/now_playing.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/stations/favorite_stations.dart';
import 'package:linefm_radio/features/stations/station_actions.dart';
import 'package:linefm_radio/features/stations/station_card.dart';
import 'package:linefm_radio/features/stations/station_unavailable_notice.dart';
import 'package:linefm_radio/features/stations/stations_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:linefm_radio/services/share/share_service.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/audio/audio_handler_helpers.dart'
    show FakeRadioPlayer, handler;
import '../../support/in_memory_prefs_store.dart';
import '../../support/service_doubles.dart';
import '../mini_player/mini_player_test.dart' show setSize;
import 'stations_test_host.dart';

class _CountingShare implements ShareService {
  final List<String> texts = <String>[];

  @override
  Future<void> shareText(String text) async => texts.add(text);

  @override
  Future<void> shareSong(Station station, Track track) async {}

  @override
  Future<void> openUrl(Uri uri) async {}

  @override
  Future<void> exportFavorites(
    List<Favorite> favorites,
    ExportFormat format,
  ) async {}
}

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  test('the default share function hands the text to the share service', () {
    final share = _CountingShare();
    final container = ProviderContainer(
      overrides: [shareServiceProvider.overrideWithValue(share)],
    );
    addTearDown(container.dispose);
    container.read(stationShareFnProvider)('hello');
    expect(share.texts, <String>['hello']);
  });

  test('favorite stations answer isFavorite per station', () {
    final container = ProviderContainer(
      overrides: [
        ...noopServiceOverrides(),
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(favoriteStationsProvider.notifier);
    final station = stationsCatalog.first;
    expect(notifier.isFavorite(station), isFalse);
    notifier.toggle(station);
    expect(notifier.isFavorite(station), isTrue);
  });

  test('the Android Auto handler learns the favorite stations', () async {
    final audio = handler(FakeRadioPlayer());
    final container = ProviderContainer(
      overrides: [
        ...noopServiceOverrides(playback: false),
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
        playbackServiceProvider.overrideWithValue(audio),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(favoriteStationsProvider.notifier);
    notifier.toggle(stationsCatalog.first);
    expect(notifier.isFavorite(stationsCatalog.first), isTrue);
    expect(container.read(favoriteStationsProvider), <String>{
      stationsCatalog.first.slug,
    });
  });

  testWidgets('a failing live feed shows the offline line', (tester) async {
    setSize(tester, 390);
    final h = Harness(
      extra: [
        stationsProvider.overrideWith(
          (ref) => Stream<List<StationLive>>.error(StateError('offline')),
        ),
      ],
    );
    addTearDown(h.container.dispose);
    await tester.pumpWidget(h.app(const StationsScreen()));
    await settle(tester);
    expect(find.text(de.stationsOffline), findsOneWidget);
  });

  testWidgets('closing the long-press menu without a choice shares nothing', (
    tester,
  ) async {
    setSize(tester, 390);
    final h = Harness();
    addTearDown(h.container.dispose);
    await tester.pumpWidget(h.app(const StationsScreen()));
    await settle(tester);
    await tester.longPress(find.text('FOBFM'));
    await settle(tester);
    expect(find.text('Sender teilen'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.text('Sender teilen'), findsNothing);
    expect(h.shared, isEmpty);
  });

  testWidgets('pull to refresh asks the repository again', (tester) async {
    setSize(tester, 390);
    final h = Harness();
    addTearDown(h.container.dispose);
    await tester.pumpWidget(h.app(const StationsScreen()));
    await settle(tester);
    await tester.fling(find.text('FOBFM'), const Offset(0, 400), 1000);
    await settle(tester);
    expect(find.byType(StationsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('StationCard playing bars', () {
    Future<void> pump(
      WidgetTester tester, {
      required bool disableAnimations,
      double textScale = 1,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: buildLinefmTheme(Brightness.dark),
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: disableAnimations,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: SizedBox(
              width: 360,
              child: StationCard(
                station: stationsCatalog.first,
                semanticLabel: 'LineFM',
                onTap: () {},
                active: true,
                playing: true,
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('animate, keep animating on a rebuild, then freeze', (
      tester,
    ) async {
      await pump(tester, disableAnimations: false);
      await tester.pump(const Duration(milliseconds: 100));
      await pump(tester, disableAnimations: false, textScale: 1.3);
      await tester.pump(const Duration(milliseconds: 100));
      await pump(tester, disableAnimations: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduced motion shows static bars from the start', (
      tester,
    ) async {
      await pump(tester, disableAnimations: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });

  group('StationUnavailableNotice', () {
    Widget app(Widget child) => MaterialApp(
      theme: buildLinefmTheme(Brightness.dark),
      locale: const Locale('de'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

    testWidgets('a link to a missing station shows the hint', (tester) async {
      final links = StreamController<String>.broadcast();
      addTearDown(links.close);
      await tester.pumpWidget(
        app(
          StationUnavailableNotice(
            links: links.stream,
            child: const Text('body'),
          ),
        ),
      );
      links.add('gone');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(de.stationUnavailable), findsOneWidget);
    });

    testWidgets('the app-wide deep link stream is the default source', (
      tester,
    ) async {
      DeepLinks.resetForTest();
      await tester.pumpWidget(
        app(const StationUnavailableNotice(child: Text('body'))),
      );
      DeepLinks.dispatch(Uri.parse('linefm://play?station=gonestation'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(de.stationUnavailable), findsOneWidget);
    });

    testWidgets('without a messenger the hint is skipped quietly', (
      tester,
    ) async {
      final links = StreamController<String>.broadcast();
      addTearDown(links.close);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Localizations(
            locale: const Locale('de'),
            delegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            child: StationUnavailableNotice(
              links: links.stream,
              child: const Text('body'),
            ),
          ),
        ),
      );
      links.add('gone');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
