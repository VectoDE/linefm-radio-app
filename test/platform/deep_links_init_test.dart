import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/platform/deep_links.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  setUp(DeepLinks.resetForTest);

  tearDown(() {
    resetDeepLinkObserverForTest();
    unbindAndroidDeepLinksForTest();
    messenger.setMockMethodCallHandler(androidDeepLinkChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group('unavailable stations', () {
    test('a listener receives the slug at once', () async {
      final received = DeepLinks.unavailable.first;
      DeepLinks.dispatch(Uri.parse('linefm://play?station=retiredstation'));
      expect(await received, 'retiredstation');
    });

    test('without a listener the slug waits for the first one', () async {
      DeepLinks.dispatch(Uri.parse('linefm://play?station=retiredstation'));
      expect(await DeepLinks.unavailable.first, 'retiredstation');
    });

    test('a listener that leaves at once leaves the slug pending', () async {
      DeepLinks.dispatch(Uri.parse('linefm://play?station=retiredstation'));
      await DeepLinks.unavailable.listen((_) {}).cancel();
      await pumpEventQueue();
      expect(await DeepLinks.unavailable.first, 'retiredstation');
    });

    test('pending links stay when the listener leaves at once', () async {
      DeepLinks.dispatch(Uri.parse('linefm://play?station=linefm'));
      await DeepLinks.stream.listen((_) {}).cancel();
      await pumpEventQueue();
      final next = await DeepLinks.stream.first;
      expect(next.queryParameters['station'], 'linefm');
    });
  });

  group('slugFromUri edge cases', () {
    test('linefm:play without a host uses the first path segment', () {
      expect(
        DeepLinks.slugFromUri(Uri.parse('linefm:play?station=linefm')),
        'linefm',
      );
      expect(
        DeepLinks.slugFromUri(Uri.parse('linefm:other?station=linefm')),
        isNull,
      );
    });

    test('a query that is not valid UTF-8 is rejected', () {
      expect(
        DeepLinks.slugFromUri(Uri.parse('linefm://play?station=%FF')),
        isNull,
      );
    });
  });

  group('initDeepLinks', () {
    testWidgets('Android: start route, start link and running links', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(androidDeepLinkChannel, (call) async {
        return call.method == 'getInitialLink'
            ? 'linefm://play?station=linefmrap'
            : null;
      });
      final links = <Uri>[];
      final sub = DeepLinks.stream.listen(links.add);
      addTearDown(sub.cancel);

      await initDeepLinks();
      await tester.pump();
      expect(links.map((u) => u.queryParameters['station']), <String>[
        'linefmrap',
      ]);

      // A second call changes nothing.
      await initDeepLinks();
      await tester.pump();
      expect(links, hasLength(1));

      // URL schemes arrive as route information (observer).
      final handled = await binding.handlePushRoute(
        'linefm://play?station=fobfm',
      );
      expect(handled, isTrue);
      await tester.pump();
      expect(links.last.queryParameters['station'], 'fobfm');
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('iOS: no channel, an unreadable start route is skipped', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      var channelCalls = 0;
      messenger.setMockMethodCallHandler(androidDeepLinkChannel, (call) async {
        channelCalls++;
        return null;
      });
      final links = <Uri>[];
      final sub = DeepLinks.stream.listen(links.add);
      addTearDown(sub.cancel);
      await initDeepLinks();
      await tester.pump();
      expect(links, isEmpty);
      expect(channelCalls, 0);
      resetDeepLinkObserverForTest();
      // Web: the player controller reads the address, nothing is bound.
      await initDeepLinks(web: true);
      expect(channelCalls, 0);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
