import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/engine.dart';
import 'package:linefm_setup/src/posix.dart';

import 'process_support.dart';
import 'support.dart';

const String _channelName = 'linefm_setup/native';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('posixSetupDir', () {
    test('macOS: Resources/setup of the bundle', () {
      final dir = posixSetupDir(
        executable: '/Volumes/App.app/Contents/MacOS/setup',
        macos: true,
      );
      expect(
        dir.path.replaceAll(r'\', '/'),
        '/Volumes/App.app/Contents/Resources/setup',
      );
    });

    test('Linux: setup folder next to the executable', () {
      final dir = posixSetupDir(
        executable: '/opt/linefm-setup/linefm_setup',
        macos: false,
      );
      expect(dir.path.replaceAll(r'\', '/'), '/opt/linefm-setup/setup');
    });

    test('defaults to the running process and host OS', () {
      final dir = posixSetupDir();
      final exeDir = File(Platform.resolvedExecutable).parent;
      final expected = Platform.isMacOS
          ? '${exeDir.parent.path}/Resources/setup'
          : '${exeDir.path}/setup';
      expect(dir.path, expected);
    });
  });

  group('loadPosixContext', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('linefm_setup_posix_');
    });

    tearDown(() => dir.deleteSync(recursive: true));

    test('no engine.sh: null, nothing is run', () async {
      final log = ProcessLog();
      expect(await loadPosixContext(dir, run: log.run), isNull);
      expect(log.runs, isEmpty);
    });

    test('parses the stdout of `engine.sh context`', () async {
      File('${dir.path}/engine.sh').writeAsStringSync('');
      final log = ProcessLog()
        ..onRun = (_) => ProcessResult(1, 0, installJson, '');
      final context = await loadPosixContext(dir, run: log.run);
      expect(context!.productName, 'LINEFM Radio');
      expect(log.runs.single.exe, '/bin/sh');
      expect(log.runs.single.args, ['${dir.path}/engine.sh', 'context']);
    });

    test('exit code other than 0, bad output or a crash: null', () async {
      File('${dir.path}/engine.sh').writeAsStringSync('');
      final log = ProcessLog()..onRun = (_) => ProcessResult(1, 3, '{}', '');
      expect(await loadPosixContext(dir, run: log.run), isNull);
      log.onRun = (_) => ProcessResult(1, 0, 'not json', '');
      expect(await loadPosixContext(dir, run: log.run), isNull);
      log.onRun = (_) => throw const ProcessException('/bin/sh', []);
      expect(await loadPosixContext(dir, run: log.run), isNull);
    });
  });

  group('ProcessSetupPlatform', () {
    late ProcessLog log;
    late ProcessSetupPlatform platform;

    ProcessSetupPlatform make(HostOs os) => ProcessSetupPlatform(
      os: os,
      runProcess: log.run,
      startProcess: log.start,
    );

    setUp(() {
      log = ProcessLog();
      platform = make(HostOs.linux);
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel(_channelName),
        null,
      );
    });

    test('forwards a close request from the runner', () async {
      var closes = 0;
      platform.closeRequests.listen((_) => closes++);
      for (final method in ['closeRequested', 'other']) {
        await messenger.handlePlatformMessage(
          _channelName,
          const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
          (_) {},
        );
      }
      await pumpEventQueue();
      expect(closes, 1);
    });

    group('start and the engine process', () {
      test('runs the engine with /bin/sh and reads its lines', () async {
        final process = FakeProcess();
        log.onStart = (_) => process;
        final events = <EngineEvent>[];
        final exits = <int>[];
        platform.events.listen(events.add);
        platform.exits.listen(exits.add);

        final result = await platform.start(
          exe: '/opt/engine.sh',
          args: ['install', '--scope', 'user'],
          elevate: false,
        );
        expect(result, StartResult.ok);
        expect(log.starts.single.exe, '/bin/sh');
        expect(log.starts.single.args, [
          '/opt/engine.sh',
          'install',
          '--scope',
          'user',
        ]);

        process
          ..out('phase copying\nunknown line\nprogress 1 4\n')
          ..err('warning: slow disk\n');
        await process.finish(0);
        await pumpEventQueue();

        expect(
          events.map((e) => e.runtimeType),
          containsAll([PhaseEvent, ProgressEvent, LogEvent]),
        );
        expect(events.whereType<PhaseEvent>().single.name, 'copying');
        expect(events.whereType<LogEvent>().single.text, 'warning: slow disk');
        expect(events, hasLength(3), reason: 'unknown line ignored');
        expect(exits, [0]);
      });

      test('a second start while the engine runs is refused', () async {
        final process = FakeProcess();
        log.onStart = (_) => process;
        expect(
          await platform.start(exe: 'e', args: const [], elevate: false),
          StartResult.ok,
        );
        expect(
          await platform.start(exe: 'e', args: const [], elevate: false),
          StartResult.failed,
        );
        expect(log.starts, hasLength(1));
        await process.finish(2);
        await pumpEventQueue();
        log.onStart = (_) => FakeProcess();
        expect(
          await platform.start(exe: 'e', args: const [], elevate: false),
          StartResult.ok,
          reason: 'the slot is free again after the engine ended',
        );
      });

      test('a process that cannot be started fails', () async {
        log.onStart = (_) => throw const ProcessException('/bin/sh', []);
        expect(
          await platform.start(exe: 'e', args: const [], elevate: false),
          StartResult.failed,
        );
      });

      test('send writes a line to stdin, false without process', () async {
        expect(await platform.send('close'), isFalse);
        final process = FakeProcess();
        log.onStart = (_) => process;
        await platform.start(exe: 'e', args: const [], elevate: false);
        expect(await platform.send('close'), isTrue);
        expect(process.written.join(), 'close\n');
        await process.closeStdin();
        expect(await platform.send('keep'), isFalse);
        await process.finish(0);
      });
    });

    group('pickFolder', () {
      test('macOS: osascript, title as argument', () async {
        platform = make(HostOs.macos);
        log.onRun = (_) => ProcessResult(1, 0, '/Users/a/Apps/\n', '');
        final path = await platform.pickFolder(initial: '/x', title: 'Pick it');
        expect(path, '/Users/a/Apps/');
        final call = log.runs.single;
        expect(call.exe, '/usr/bin/osascript');
        expect(call.args.last, 'Pick it');
        expect(call.args.join(' '), isNot(contains('/x')));
      });

      test('Linux: zenity with the start folder', () async {
        log.onRun = (_) => ProcessResult(1, 0, '/home/a/apps\n', '');
        final path = await platform.pickFolder(
          initial: '/home/a',
          title: 'Pick it',
        );
        expect(path, '/home/a/apps');
        expect(log.runs.single.exe, 'zenity');
        expect(log.runs.single.args, [
          '--file-selection',
          '--directory',
          '--title=Pick it',
          '--filename=/home/a/',
        ]);
      });

      test('cancel, empty answer and missing dialog give null', () async {
        log.onRun = (_) => ProcessResult(1, 1, '', '');
        expect(await platform.pickFolder(initial: '/', title: 't'), isNull);
        log.onRun = (_) => ProcessResult(1, 0, '  \n', '');
        expect(await platform.pickFolder(initial: '/', title: 't'), isNull);
        log.onRun = (_) => throw const ProcessException('zenity', []);
        expect(await platform.pickFolder(initial: '/', title: 't'), isNull);
      });
    });

    group('launch', () {
      test('macOS: open, true on exit code 0', () async {
        platform = make(HostOs.macos);
        expect(await platform.launch('/Applications/App.app'), isTrue);
        expect(log.runs.single.exe, '/usr/bin/open');
        expect(log.runs.single.args, ['/Applications/App.app']);
        log.onRun = (_) => ProcessResult(1, 1, '', '');
        expect(await platform.launch('/Applications/App.app'), isFalse);
      });

      test('Linux: detached start of the app', () async {
        expect(await platform.launch('/opt/linefm/linefm_radio'), isTrue);
        expect(log.starts.single.exe, '/opt/linefm/linefm_radio');
        expect(log.starts.single.mode, ProcessStartMode.detached);
        log.onStart = (_) => throw const ProcessException('x', []);
        expect(await platform.launch('/opt/linefm/linefm_radio'), isFalse);
      });
    });

    group('openUrl', () {
      test('only http and https, opened with open or xdg-open', () async {
        expect(await platform.openUrl('https://linefm.de/a?b=1'), isTrue);
        expect(log.runs.single.exe, 'xdg-open');
        expect(log.runs.single.args, ['https://linefm.de/a?b=1']);
        platform = make(HostOs.macos);
        expect(await platform.openUrl('http://linefm.de'), isTrue);
        expect(log.runs.last.exe, '/usr/bin/open');
      });

      test('other schemes and broken URLs are refused', () async {
        expect(await platform.openUrl('file:///etc/passwd'), isFalse);
        expect(await platform.openUrl('javascript:alert(1)'), isFalse);
        expect(await platform.openUrl('http://['), isFalse);
        expect(log.runs, isEmpty);
      });

      test('failure of the opener gives false', () async {
        log.onRun = (_) => ProcessResult(1, 4, '', '');
        expect(await platform.openUrl('https://linefm.de'), isFalse);
        log.onRun = (_) => throw const ProcessException('xdg-open', []);
        expect(await platform.openUrl('https://linefm.de'), isFalse);
      });
    });

    test(
      'windowAction forwards to the runner and survives its absence',
      () async {
        final calls = <MethodCall>[];
        messenger.setMockMethodCallHandler(const MethodChannel(_channelName), (
          call,
        ) async {
          calls.add(call);
          return null;
        });
        await platform.windowAction('minimize');
        expect(calls.single.method, 'window');
        expect(calls.single.arguments, 'minimize');
        messenger.setMockMethodCallHandler(
          const MethodChannel(_channelName),
          (call) async => throw MissingPluginException(),
        );
        await platform.windowAction('startDrag');
      },
    );
  });
}
