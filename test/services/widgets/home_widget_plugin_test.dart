import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/widgets/home_widget_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const widgetChannel = MethodChannel('home_widget');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Directory support;
  var failWidget = false;

  setUp(() async {
    calls.clear();
    failWidget = false;
    support = await Directory.systemTemp.createTemp('linefm_widget_test');
    messenger
      ..setMockMethodCallHandler(widgetChannel, (call) async {
        calls.add(call);
        if (failWidget) throw PlatformException(code: 'no widget host');
        return true;
      })
      ..setMockMethodCallHandler(pathChannel, (call) async => support.path);
  });

  tearDown(() async {
    messenger
      ..setMockMethodCallHandler(widgetChannel, null)
      ..setMockMethodCallHandler(pathChannel, null);
    debugDefaultTargetPlatformOverride = null;
    if (support.existsSync()) await support.delete(recursive: true);
  });

  const track = Track(
    artist: 'Daft Punk',
    title: 'One More Time',
    artworkUrl:
        'https://is1-ssl.mzstatic.com/image/thumb/Music/v4/ab/600x600bb.jpg',
  );
  final station = stationBySlug('linefm')!;

  group('the home_widget plugin backend', () {
    test('values, cover file and refresh reach the plugin', () async {
      final sync = AndroidHomeWidgetSync(
        fetchCover: (_) async => Uint8List.fromList(<int>[1, 2, 3]),
        locale: () => const Locale('en'),
      );

      await sync.update(station: station, track: track, playing: true);

      final methods = calls.map((c) => c.method);
      expect(methods, contains('saveWidgetData'));
      expect(methods.last, 'updateWidget');
      final cover = File('${support.path}/home_widget/linefm_cover.jpg');
      expect(cover.readAsBytesSync(), <int>[1, 2, 3]);
      final coverPath = calls.lastWhere(
        (c) =>
            c.method == 'saveWidgetData' &&
            (c.arguments as Map<Object?, Object?>)['id'] ==
                HomeWidgetKeys.coverPath,
      );
      expect(
        (coverPath.arguments as Map<Object?, Object?>)['data'],
        endsWith('linefm_cover.jpg'),
      );
    });

    test('a failing plugin is logged and later updates still run', () async {
      final sync = AndroidHomeWidgetSync(
        fetchCover: (_) async => null,
        locale: () => const Locale('en'),
      );
      failWidget = true;
      await sync.update(station: station, track: track, playing: true);
      failWidget = false;
      calls.clear();

      await sync.update(station: station, track: track, playing: false);

      expect(calls, isNotEmpty);
    });
  });

  group('the cover download', () {
    Future<void> updateWith(http.Client client, _Recorder backend) async {
      final sync = AndroidHomeWidgetSync(
        backend: backend,
        locale: () => const Locale('en'),
      );
      await http.runWithClient(
        () => sync.update(station: station, track: track, playing: true),
        () => client,
      );
    }

    test('a loaded image is stored as the cover', () async {
      final backend = _Recorder();
      await updateWith(
        MockClient((_) async => http.Response.bytes(<int>[9, 9], 200)),
        backend,
      );

      expect(backend.covers, <List<int>>[
        <int>[9, 9],
      ]);
    });

    test('a failing download falls back to the station logo', () async {
      final backend = _Recorder();
      await updateWith(
        MockClient((_) async => throw http.ClientException('offline')),
        backend,
      );

      expect(backend.covers, isEmpty);
      expect(backend.data[HomeWidgetKeys.coverPath], isNull);
    });
  });

  group('which implementation runs', () {
    test('Android and iOS write the widget', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(createHomeWidgetSync(), isA<AndroidHomeWidgetSync>());
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(createHomeWidgetSync(), isA<AndroidHomeWidgetSync>());
    });

    test('other platforms do nothing', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final sync = createHomeWidgetSync();
      expect(sync, isA<NoopHomeWidgetSync>());
      await sync.update(playing: false);
    });
  });

  group('initializing the widget', () {
    test('desktop does nothing', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await initHomeWidget();
      expect(calls, isEmpty);
    });

    test('Android resets a stale playing state', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await initHomeWidget();
      expect(calls.map((c) => c.method), <String>[
        'saveWidgetData',
        'updateWidget',
      ]);
    });

    test('iOS sets the app group first', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await initHomeWidget();
      expect(calls.first.method, 'setAppGroupId');
      expect(calls, hasLength(3));
    });

    test('a plugin error is logged, not thrown', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      failWidget = true;
      await expectLater(initHomeWidget(), completes);
    });
  });
}

class _Recorder implements HomeWidgetBackend {
  final Map<String, Object?> data = <String, Object?>{};
  final List<List<int>> covers = <List<int>>[];

  @override
  Future<void> save(String key, Object? value) async => data[key] = value;

  @override
  Future<void> saveCover(Uint8List bytes) async => covers.add(bytes);

  @override
  Future<void> refresh() async {}
}
