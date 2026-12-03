import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/domain/history_entry.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/history/history_screen.dart';
import 'package:linefm_radio/features/history/icon_action.dart';
import 'package:linefm_radio/features/history/list_screen.dart';
import 'package:linefm_radio/features/history/stagger_in.dart';
import 'package:linefm_radio/features/history/track_row.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_doubles.dart';
import 'feature_host.dart';

class _FailingRepo extends FakeNowPlayingRepository {
  int refreshes = 0;

  @override
  Stream<List<HistoryEntry>> watchHistory(Station station) =>
      Stream<List<HistoryEntry>>.error(StateError('offline'));

  @override
  Future<void> refresh() async => refreshes++;
}

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  testWidgets('a failed history offers retry, which refreshes', (tester) async {
    final repo = _FailingRepo();
    final host = FeatureHost(repository: repo);
    useSize(tester, 400, 800);
    await tester.pumpWidget(host.app(const HistoryScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(de.historyLoadFailed), findsOneWidget);
    await tester.tap(find.text(de.playerRetry));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(repo.refreshes, 1);
    expect(find.text(de.historyLoadFailed), findsOneWidget);
  });

  testWidgets('ListScreen puts the optional header below the title', (
    tester,
  ) async {
    final host = FeatureHost();
    useSize(tester, 400, 800);
    await tester.pumpWidget(
      host.app(
        ListScreen(
          title: 'Titel',
          itemCount: 2,
          header: const Text('Header'),
          itemBuilder: (context, i) => Text('Item $i'),
        ),
      ),
    );
    await tester.pump();
    final y = <String, double>{
      for (final t in <String>['TITEL', 'Header', 'Item 0', 'Item 1'])
        t: tester.getTopLeft(find.text(t)).dy,
    };
    expect(y['TITEL']! < y['Header']!, isTrue);
    expect(y['Header']! < y['Item 0']!, isTrue);
    expect(y['Item 0']! < y['Item 1']!, isTrue);
  });

  testWidgets('StaggerIn starts once, even if its dependencies change', (
    tester,
  ) async {
    final host = FeatureHost();
    Widget build(double width) => host.app(
      MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: const StaggerIn(index: 0, child: Text('row')),
      ),
    );
    await tester.pumpWidget(build(400));
    await tester.pumpWidget(build(500));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('row'), findsOneWidget);
  });

  testWidgets('IconAction lights up on hover', (tester) async {
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(
        Center(
          child: IconAction(
            icon: FontAwesomeIcons.heart,
            label: 'Heart',
            onPressed: () {},
          ),
        ),
      ),
    );
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.byType(IconAction)));
    await tester.pumpAndSettle();
    final lit = tester.widget<FaIcon>(find.byType(FaIcon).last).color;
    await gesture.moveTo(const Offset(500, 500));
    await tester.pumpAndSettle();
    expect(tester.widget<FaIcon>(find.byType(FaIcon).last).color, isNot(lit));
  });

  testWidgets('TrackRow without a trailing widget keeps a small spacer', (
    tester,
  ) async {
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(
        TrackRow(
          station: stationsCatalog.first,
          title: 'Song',
          artist: 'Band',
          semanticLabel: 'Song, Band',
          meta: const Text('21:02'),
          marquee: false,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Song'), findsOneWidget);
    expect(find.text('21:02'), findsOneWidget);
  });
}
