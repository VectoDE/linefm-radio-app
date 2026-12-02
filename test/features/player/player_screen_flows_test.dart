import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/player/player_schedule.dart';
import 'package:linefm_radio/features/player/player_screen.dart';
import 'package:linefm_radio/features/player/player_strings.dart';
import 'package:linefm_radio/features/player/player_view.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/in_memory_prefs_store.dart';
import '../../support/service_doubles.dart';
import '../../support/test_doubles.dart';
import '../feature_host.dart';

const _track = Track(artist: 'James Hype', title: 'Ferrari');

/// Playback that always fails to start, so the error line with its retry
/// button is shown.
class _FailingPlayback implements PlaybackService {
  PlayerUiState _state = const PlayerUiState();
  final StreamController<PlayerUiState> _controller =
      StreamController<PlayerUiState>.broadcast();
  int starts = 0;

  @override
  PlayerUiState get state => _state;

  @override
  Stream<PlayerUiState> get stateStream => _controller.stream;

  @override
  Future<void> playStation(Station station) async {
    starts++;
    _state = _state.copyWith(status: PlayerStatus.error, station: station);
    _controller.add(_state);
  }

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> updateNowPlaying(Station station, Track? track) async {}

  @override
  Future<void> dispose() => _controller.close();
}

class _Artwork implements ArtworkService {
  _Artwork(this.url);

  final String? url;

  @override
  Future<ArtworkResult?> lookup(Track track, {bool priority = false}) async =>
      ArtworkResult(trackViewUrl: url);
}

class _Share extends NoopShareService {
  _Share({this.failing = false});

  final bool failing;
  final List<Uri> opened = <Uri>[];

  @override
  Future<void> openUrl(Uri uri) async {
    if (failing) throw StateError('no browser');
    opened.add(uri);
  }
}

class _BareGap extends LeafRenderObjectWidget {
  const _BareGap();

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSlotGap(6);
}

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  late ProviderContainer container;

  Future<void> pumpScreen(
    WidgetTester tester, {
    required List<Override> extra,
    bool? embedded,
  }) async {
    useSize(tester, 390, 844);
    container = ProviderContainer(
      overrides: [
        ...noopServiceOverrides(playback: false, share: false, artwork: false),
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
        nowPlayingRepositoryProvider.overrideWithValue(
          FakeNowPlayingRepository(
            tracks: <String, Track>{
              for (final s in stationsCatalog) s.slug: _track,
            },
          ),
        ),
        ...extra,
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildLinefmTheme(Brightness.dark),
          locale: const Locale('de'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PlayerScreen(embedded: embedded)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('PlayerScreen', () {
    testWidgets('error line offers a retry that starts the stream again', (
      tester,
    ) async {
      final playback = _FailingPlayback();
      await pumpScreen(
        tester,
        extra: [playbackServiceProvider.overrideWithValue(playback)],
      );
      await tester.tap(find.bySemanticsLabel('Stream starten'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(de.playerStreamError), findsOneWidget);
      final before = playback.starts;
      await tester.tap(find.text(de.playerRetry));
      await tester.pump(const Duration(milliseconds: 400));
      expect(playback.starts, before + 1);
    });

    testWidgets('Apple Music uses the iTunes link, else a search link', (
      tester,
    ) async {
      final share = _Share();
      await pumpScreen(
        tester,
        extra: [
          shareServiceProvider.overrideWithValue(share),
          artworkProvider.overrideWithValue(
            _Artwork('https://music.apple.com/de/album/x'),
          ),
        ],
      );
      await tester.tap(find.bySemanticsLabel('Song öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apple Music'));
      await tester.pumpAndSettle();
      expect(share.opened.single.toString(), contains('music.apple.com/de'));
    });

    testWidgets('without an iTunes hit Apple Music searches by title', (
      tester,
    ) async {
      final share = _Share();
      await pumpScreen(
        tester,
        extra: [
          shareServiceProvider.overrideWithValue(share),
          artworkProvider.overrideWithValue(_Artwork(null)),
        ],
      );
      await tester.tap(find.bySemanticsLabel('Song öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apple Music'));
      await tester.pumpAndSettle();
      final uri = share.opened.single;
      expect(uri.host, 'music.apple.com');
      expect(uri.queryParameters['term'], 'James Hype Ferrari');
    });

    testWidgets('YouTube Music opens its search', (tester) async {
      final share = _Share();
      await pumpScreen(
        tester,
        extra: [shareServiceProvider.overrideWithValue(share)],
      );
      await tester.tap(find.bySemanticsLabel('Song öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('YouTube Music'));
      await tester.pumpAndSettle();
      expect(share.opened.single.host, contains('youtube'));
    });

    testWidgets('a link that cannot be opened shows the hint', (tester) async {
      await pumpScreen(
        tester,
        extra: [shareServiceProvider.overrideWithValue(_Share(failing: true))],
      );
      await tester.tap(find.bySemanticsLabel('Song öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spotify'));
      await tester.pumpAndSettle();
      expect(find.text(de.linkOpenError), findsOneWidget);
    });

    testWidgets('closing the player returns to the station list', (
      tester,
    ) async {
      await pumpScreen(tester, extra: const <Override>[], embedded: false);
      container.read(navigationProvider.notifier).go(AppScreen.player);
      expect(container.read(navigationProvider), AppScreen.player);
      tester.widget<PlayerView>(find.byType(PlayerView)).onClose!();
      expect(container.read(navigationProvider), AppScreen.stations);
    });
  });

  group('PlayerView', () {
    Future<void> pumpView(
      WidgetTester tester, {
      PlayerStatus status = PlayerStatus.idle,
      Widget? airPlaySlot,
      VoidCallback? onClose,
      bool embedded = false,
    }) async {
      useSize(tester, 390, 844);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLinefmTheme(Brightness.dark),
          locale: const Locale('de'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => PlayerView(
              data: PlayerViewData(
                station: stationsCatalog.first,
                track: _track,
                status: status,
              ),
              strings: PlayerStrings.of(AppLocalizations.of(context)),
              embedded: embedded,
              onTogglePlayback: () {},
              onShuffle: () {},
              onToggleFavorite: () {},
              onShare: () {},
              onOpenMusicLinks: () {},
              onNextStation: () {},
              onPreviousStation: () {},
              onClose: onClose,
              airPlaySlot: airPlaySlot,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('reconnecting shows its status line', (tester) async {
      await pumpView(tester, status: PlayerStatus.reconnecting);
      expect(find.text(de.playerReconnecting), findsOneWidget);
    });

    testWidgets('the AirPlay slot is placed next to the other actions', (
      tester,
    ) async {
      const key = ValueKey<String>('airplay');
      await pumpView(
        tester,
        airPlaySlot: const SizedBox.square(key: key, dimension: 48),
      );
      expect(find.byKey(key), findsOneWidget);
    });

    testWidgets('only a fast downward drag calls onClose', (tester) async {
      var closed = 0;
      await pumpView(tester, onClose: () => closed++);
      await tester.drag(find.text('FERRARI'), const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 400));
      expect(closed, 0);
      await tester.fling(find.text('FERRARI'), const Offset(0, 400), 3000);
      await tester.pump(const Duration(milliseconds: 400));
      expect(closed, 1);
    });

    testWidgets('embedded or without onClose ignores vertical drags', (
      tester,
    ) async {
      await pumpView(tester, embedded: true, onClose: () {});
      await tester.fling(find.text('FERRARI'), const Offset(0, 400), 3000);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });

  group('ScheduleStrings', () {
    test('every weekday has its own name', () {
      final s = ScheduleStrings.of(de);
      final names = <String>[
        for (var d = DateTime.monday; d <= DateTime.sunday; d++) s.dayName(d),
      ];
      expect(names.toSet(), hasLength(7));
      expect(names.first, de.scheduleDayMon);
      expect(names.last, de.scheduleDaySun);
    });
  });

  group('RenderSlotGap', () {
    testWidgets('pads a child by the gap on both sides', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SlotGap(gap: 10, child: SizedBox(width: 40, height: 20)),
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byType(SlotGap));
      expect(box.size, const Size(60, 20));
    });

    testWidgets('an empty child collapses and a new gap relayouts', (
      tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SlotGap(gap: 10, child: SizedBox.shrink())),
        ),
      );
      expect(
        tester.renderObject<RenderBox>(find.byType(SlotGap)).size,
        Size.zero,
      );
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SlotGap(gap: 12, child: SizedBox(width: 40, height: 20)),
          ),
        ),
      );
      expect(
        tester.renderObject<RenderBox>(find.byType(SlotGap)).size.width,
        64,
      );
    });

    testWidgets('a gap without any child has no size', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: _BareGap()),
        ),
      );
      expect(
        tester.renderObject<RenderBox>(find.byType(_BareGap)).size,
        Size.zero,
      );
    });

    test('intrinsic sizes and dry layout include the gap', () {
      final gap = RenderSlotGap(8);
      expect(gap.computeMinIntrinsicWidth(10), 0);
      expect(gap.computeMaxIntrinsicWidth(10), 0);
      expect(gap.computeMinIntrinsicHeight(10), 0);
      expect(gap.computeMaxIntrinsicHeight(10), 0);
      expect(gap.getDryLayout(const BoxConstraints()), Size.zero);
      gap.child = RenderConstrainedBox(
        additionalConstraints: const BoxConstraints.tightFor(
          width: 30,
          height: 12,
        ),
      );
      expect(gap.computeMinIntrinsicWidth(10), 46);
      expect(gap.computeMaxIntrinsicWidth(10), 46);
      expect(gap.computeMinIntrinsicHeight(100), 12);
      expect(gap.computeMaxIntrinsicHeight(100), 12);
      expect(gap.getDryLayout(const BoxConstraints()), const Size(46, 12));
      gap.gap = 8;
      expect(gap.computeMinIntrinsicWidth(10), 46);
      gap.gap = 9;
      expect(gap.gap, 9);
      expect(gap.computeMinIntrinsicWidth(10), 48);
    });
  });
}
