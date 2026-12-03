import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/engine.dart';

const String _channelName = 'linefm_setup/native';
const MethodCodec _codec = StandardMethodCodec();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('EngineEvent.parse separators', () {
    test('space, tab or both split verb and rest', () {
      expect(
        (EngineEvent.parse('phase\tcopying')! as PhaseEvent).name,
        'copying',
      );
      expect(
        (EngineEvent.parse('log a\tb')! as LogEvent).text,
        'a\tb',
        reason: 'space comes first, the tab belongs to the text',
      );
      expect((EngineEvent.parse('running\tA B')! as RunningEvent).apps, [
        'A B',
      ], reason: 'tab comes first, the space belongs to the name');
    });

    test('lines without separator', () {
      expect(EngineEvent.parse('hello'), isA<HelloEvent>());
      expect((EngineEvent.parse('running')! as RunningEvent).apps, isEmpty);
      expect((EngineEvent.parse('phase')! as PhaseEvent).name, '');
      final res = EngineEvent.parse('result 3')! as ResultEvent;
      expect((res.code, res.message), (3, ''));
      expect(EngineEvent.parse('result'), isNull);
    });

    test('running ignores empty names', () {
      final r = EngineEvent.parse('running\tA\t\t B ')! as RunningEvent;
      expect(r.apps, ['A', ' B ']);
    });

    test('progress needs two non-negative numbers', () {
      expect(EngineEvent.parse('progress 1'), isNull);
      expect(EngineEvent.parse('progress 1 2 3'), isNull);
      expect(EngineEvent.parse('progress x 2'), isNull);
      expect(EngineEvent.parse('progress 1 x'), isNull);
      expect(EngineEvent.parse('progress -1 2'), isNull);
      expect(EngineEvent.parse('progress 1 -2'), isNull);
      final p = EngineEvent.parse('progress 0 0')! as ProgressEvent;
      expect((p.done, p.total), (0, 0));
    });
  });

  group('NativeSetupPlatform', () {
    late NativeSetupPlatform platform;
    final calls = <MethodCall>[];
    Object? Function(MethodCall call)? answer;

    setUp(() {
      calls.clear();
      answer = null;
      platform = NativeSetupPlatform();
      messenger.setMockMethodCallHandler(const MethodChannel(_channelName), (
        call,
      ) async {
        calls.add(call);
        return answer?.call(call);
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel(_channelName),
        null,
      );
    });

    Future<void> fromNative(String method, [Object? arguments]) async {
      await messenger.handlePlatformMessage(
        _channelName,
        _codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );
    }

    test('forwards engine lines, exit codes and close requests', () async {
      final events = <EngineEvent>[];
      final exits = <int>[];
      var closes = 0;
      platform.events.listen(events.add);
      platform.exits.listen(exits.add);
      platform.closeRequests.listen((_) => closes++);

      await fromNative('line', 'phase copying');
      await fromNative('line', 'garbage');
      await fromNative('line');
      await fromNative('line', 'hello');
      await fromNative('engineExit', 5);
      await fromNative('engineExit');
      await fromNative('closeRequested');
      await fromNative('somethingElse');
      await pumpEventQueue();

      expect(events.map((e) => e.runtimeType), [PhaseEvent, HelloEvent]);
      expect((events.first as PhaseEvent).name, 'copying');
      expect(exits, [5, ExitCode.failed]);
      expect(closes, 1);
    });

    test('start passes exe, args and elevation to the runner', () async {
      answer = (_) => true;
      final result = await platform.start(
        exe: r'C:\setup.exe',
        args: ['install'],
        elevate: true,
      );
      expect(result, StartResult.ok);
      expect(calls.single.method, 'start');
      expect(calls.single.arguments, {
        'exe': r'C:\setup.exe',
        'args': ['install'],
        'elevate': true,
      });
    });

    test('start maps a refused elevation and other errors', () async {
      answer = (_) => throw PlatformException(code: 'cancelled');
      expect(
        await platform.start(exe: 'x', args: const [], elevate: true),
        StartResult.cancelledByUser,
      );
      answer = (_) => throw PlatformException(code: 'boom');
      expect(
        await platform.start(exe: 'x', args: const [], elevate: false),
        StartResult.failed,
      );
    });

    test(
      'send, launch and openUrl return the runner answer or false',
      () async {
        answer = (_) => true;
        expect(await platform.send('close'), isTrue);
        expect(await platform.launch('app.exe'), isTrue);
        expect(await platform.openUrl('https://linefm.de'), isTrue);
        expect(calls.map((c) => c.method), ['send', 'launch', 'openUrl']);
        expect(calls.map((c) => c.arguments), [
          'close',
          'app.exe',
          'https://linefm.de',
        ]);
        answer = (_) => null;
        expect(await platform.send('close'), isFalse);
        expect(await platform.launch('app.exe'), isFalse);
        expect(await platform.openUrl('https://linefm.de'), isFalse);
      },
    );

    test('pickFolder returns the chosen folder or null', () async {
      answer = (_) => r'D:\Apps';
      expect(
        await platform.pickFolder(initial: r'C:\', title: 'Pick'),
        r'D:\Apps',
      );
      expect(calls.single.arguments, {'initial': r'C:\', 'title': 'Pick'});
      answer = (_) => null;
      expect(await platform.pickFolder(initial: 'x', title: 'y'), isNull);
    });

    test('windowAction forwards and swallows an old runner', () async {
      await platform.windowAction('minimize');
      expect(calls.single.method, 'window');
      expect(calls.single.arguments, 'minimize');
      answer = (_) => throw PlatformException(code: 'unimplemented');
      await platform.windowAction('startDrag');
      expect(calls.last.arguments, 'startDrag');
    });
  });
}
