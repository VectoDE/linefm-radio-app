import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/mini_player/mini_player.dart';
import 'package:material_ui/material_ui.dart';

import '../stations/stations_test_host.dart';
import 'mini_player_test.dart' show setSize, slotHost;

/// Track shapes the mini player has to render: with a cover, a song that
/// is only the last one seen, and a track without an artist.
void main() {
  Future<Harness> show(WidgetTester tester, Track track) async {
    setSize(tester, 390);
    final h = Harness(
      extra: [
        currentTrackProvider.overrideWithValue(AsyncValue<Track?>.data(track)),
      ],
    );
    addTearDown(h.container.dispose);
    await tester.pumpWidget(slotHost(h, const MiniPlayer()));
    await settle(tester);
    return h;
  }

  testWidgets('a cover is blurred behind the text, a failed load is quiet', (
    tester,
  ) async {
    await show(
      tester,
      const Track(
        artist: 'Band',
        title: 'Song',
        artworkUrl: 'https://cdn.linefm.de/cover.jpg',
      ),
    );
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.text('Song'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a track that is only the last one seen says so', (tester) async {
    await show(
      tester,
      const Track(artist: 'Band', title: 'Song', lastSeen: true),
    );
    expect(find.text('Zuletzt gesehen'), findsWidgets);
  });

  testWidgets('without an artist only the title line is shown', (tester) async {
    await show(tester, const Track(artist: '', title: 'Song'));
    expect(find.text('Song'), findsWidgets);
    expect(find.text('Band'), findsNothing);
  });
}
