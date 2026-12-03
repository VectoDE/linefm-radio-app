import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/platform/web_routes.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('WebRoutes', () {
    test('every area has its own path and finds its way back', () {
      expect(WebRoutes.paths.keys, containsAll(AppScreen.values));
      expect(
        WebRoutes.paths.values.toSet(),
        hasLength(AppScreen.values.length),
      );
      for (final screen in AppScreen.values) {
        expect(WebRoutes.screenFor(WebRoutes.pathFor(screen)), screen);
      }
    });

    test('spelling: upper/lower case and trailing slash', () {
      expect(WebRoutes.screenFor('/History/'), AppScreen.history);
      expect(WebRoutes.screenFor(''), AppScreen.stations);
      expect(WebRoutes.screenFor('/'), AppScreen.stations);
    });

    test('unknown path', () {
      expect(WebRoutes.screenFor('/gibtsnicht'), isNull);
      expect(WebRoutes.screenFor('/assets/x.png'), isNull);
    });
  });

  group('WebRouteSync', () {
    Future<ProviderContainer> pump(
      WidgetTester tester,
      Uri? uri, {
      bool enabled = true,
    }) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: WebRouteSync(
              enabled: enabled,
              initialUri: uri,
              child: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      return container;
    }

    testWidgets('start on /favorites opens the favorites', (tester) async {
      final c = await pump(
        tester,
        Uri.parse('https://app.linefm.de/favorites'),
      );
      expect(c.read(navigationProvider), AppScreen.favorites);
    });

    testWidgets('start on / stays on the stations', (tester) async {
      final c = await pump(
        tester,
        Uri.parse('https://app.linefm.de/?station=linefm'),
      );
      expect(c.read(navigationProvider), AppScreen.stations);
    });

    testWidgets('unknown path stays on the stations', (tester) async {
      final c = await pump(tester, Uri.parse('https://app.linefm.de/x'));
      expect(c.read(navigationProvider), AppScreen.stations);
    });

    testWidgets('outside the web: no effect', (tester) async {
      final c = await pump(
        tester,
        Uri.parse('https://app.linefm.de/history'),
        enabled: false,
      );
      expect(c.read(navigationProvider), AppScreen.stations);
    });

    testWidgets('without a start address the area stays and the bar follows', (
      tester,
    ) async {
      final c = await pump(tester, null);
      expect(c.read(navigationProvider), AppScreen.stations);
    });
  });

  group('WebRouteSync history', () {
    late List<(String, String?, bool)> written;
    late void Function(String path)? pop;
    late int unlistened;

    Future<ProviderContainer> pump(WidgetTester tester, {Uri? uri}) async {
      written = <(String, String?, bool)>[];
      pop = null;
      unlistened = 0;
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: WebRouteSync(
              enabled: true,
              initialUri: uri,
              listenPop: (onChange) {
                pop = onChange;
                return () => unlistened++;
              },
              setPath: (path, {String? query, bool push = false}) =>
                  written.add((path, query, push)),
              child: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      return container;
    }

    testWidgets('area changes push, pages outside the shell write nothing', (
      tester,
    ) async {
      final c = await pump(tester);
      c.read(navigationProvider.notifier).go(AppScreen.history);
      await tester.pump();
      expect(written.last, ('/history', null, true));
      final before = written.length;
      c.read(navigationProvider.notifier).go(AppScreen.legal);
      await tester.pump();
      expect(written, hasLength(before));
    });

    testWidgets('back button switches the area and only replaces', (
      tester,
    ) async {
      final c = await pump(tester);
      c.read(navigationProvider.notifier).go(AppScreen.favorites);
      await tester.pump();
      pop!('/history');
      await tester.pump();
      expect(c.read(navigationProvider), AppScreen.history);
      expect(written.last, ('/history', null, false));
    });

    testWidgets('back to an unknown or the current path changes nothing', (
      tester,
    ) async {
      final c = await pump(tester);
      c.read(navigationProvider.notifier).go(AppScreen.player);
      await tester.pump();
      final before = written.length;
      pop!('/unknown');
      pop!('/player');
      await tester.pump();
      expect(c.read(navigationProvider), AppScreen.player);
      expect(written, hasLength(before));
    });

    testWidgets('after dispose the listener is gone and pops are ignored', (
      tester,
    ) async {
      final c = await pump(tester);
      final onPop = pop!;
      await tester.pumpWidget(const SizedBox());
      expect(unlistened, 1);
      onPop('/history');
      expect(c.read(navigationProvider), AppScreen.stations);
    });
  });
}
