import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/main.dart' as app;
import 'package:linefm_setup/src/app.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/engine.dart';
import 'package:linefm_setup/src/launch.dart';
import 'package:linefm_setup/src/posix.dart';

import 'process_support.dart';
import 'support.dart';

/// context.json as `engine.sh context` prints it on Linux.
const String _linuxJson =
    '{"mode":"install","os":"linux","engine":"/x/engine.sh",'
    '"product":{"name":"LINEFM Radio","version":"1.2.0","publisher":"P",'
    '"exe":"linefm_radio","url":"https://app.linefm.de",'
    '"dirName":"linefm-radio"},"installed":{},'
    '"defaults":{"scope":"user","userDir":"/home/a/.local/share/linefm-radio",'
    '"machineDir":"/opt/linefm-radio"},"elevated":true,"sizeBytes":1048576,'
    '"target":""}';

void main() {
  late Directory tmp;
  late List<int> exits;
  late ProcessLog log;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('linefm_launch_');
    exits = [];
    log = ProcessLog();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  SetupHost windows({Map<String, String> environment = const {}}) {
    Directory('${tmp.path}/exe').createSync(recursive: true);
    return SetupHost(
      setupDir: null,
      executableDir: Directory('${tmp.path}/exe'),
      environment: environment,
      exit: exits.add,
    );
  }

  SetupHost posix({Map<String, String> environment = const {}}) {
    Directory('${tmp.path}/setup').createSync(recursive: true);
    File('${tmp.path}/setup/engine.sh').writeAsStringSync('');
    return SetupHost(
      setupDir: Directory('${tmp.path}/setup'),
      executableDir: Directory('${tmp.path}/exe'),
      environment: environment,
      exit: exits.add,
      runProcess: log.run,
      startProcess: log.start,
    );
  }

  String contextFile(String text, [String name = 'context.json']) {
    final file = File('${tmp.path}/$name')..writeAsStringSync(text);
    return file.path;
  }

  /// Runs [body] in real time (files and processes) and lets the root widget
  /// attach, then renders the first frame.
  Future<void> launch(WidgetTester tester, Future<void> Function() body) async {
    tester.view.physicalSize = const Size(844, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await body();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
  }

  SetupApp theApp(WidgetTester tester) =>
      tester.widget<SetupApp>(find.byType(SetupApp));

  group('SetupHost.system', () {
    test('describes the running process', () {
      final host = SetupHost.system();
      expect(host.posix, !Platform.isWindows);
      expect(
        host.setupDir?.path,
        Platform.isWindows ? null : posixSetupDir().path,
      );
      expect(
        host.executableDir.path,
        File(Platform.resolvedExecutable).parent.path,
      );
      expect(host.environment, Platform.environment);
      expect(host.exit, same(exit));
      expect(host.runProcess, same(Process.run));
      expect(host.startProcess, same(Process.start));
    });

    test('main starts from the process host by default', () {
      expect(app.setupHost.posix, !Platform.isWindows);
    });
  });

  group('Windows', () {
    testWidgets('--context file: shows the welcome page and the licence', (
      tester,
    ) async {
      File('${tmp.path}/exe/LICENSE.txt').createSync(recursive: true);
      File('${tmp.path}/exe/LICENSE.txt').writeAsStringSync('MIT-like text\n');
      final path = contextFile(installJson);
      await launch(tester, () => runSetup(['x', '--context', path], windows()));
      expect(exits, isEmpty);
      final controller = theApp(tester).controller;
      expect(controller.platform, isA<NativeSetupPlatform>());
      expect(controller.licenseText, 'MIT-like text\n');
      expect(controller.context.productName, 'LINEFM Radio');
      expect(find.text('Install LINEFM Radio'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an empty or missing LICENSE.txt gives no licence text', (
      tester,
    ) async {
      final path = contextFile(installJson);
      await launch(tester, () => runSetup(['--context', path], windows()));
      expect(theApp(tester).controller.licenseText, isNull);
      await tester.pumpWidget(const SizedBox());

      File('${tmp.path}/exe/LICENSE.txt').writeAsStringSync(' \n ');
      await launch(tester, () => runSetup(['--context', path], windows()));
      expect(theApp(tester).controller.licenseText, isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no usable context ends with exit code 1', (tester) async {
      final cases = <List<String>>[
        const [],
        const ['--other', 'x'],
        const ['--context'],
        ['--context', '${tmp.path}/missing.json'],
        ['--context', contextFile('not json', 'bad.json')],
        ['--context', contextFile('[]', 'list.json')],
      ];
      for (final args in cases) {
        exits.clear();
        await launch(tester, () => runSetup(args, windows()));
        expect(exits, [ExitCode.badArgs], reason: '$args');
      }
    });
  });

  group('macOS and Linux', () {
    testWidgets('engine.sh context: process platform and licence', (
      tester,
    ) async {
      final host = posix();
      File('${tmp.path}/setup/LICENSE.txt').writeAsStringSync('Licence');
      log.onRun = (_) => ProcessResult(1, 0, _linuxJson, '');
      await launch(tester, () => runSetup(const [], host));
      expect(exits, isEmpty);
      final controller = theApp(tester).controller;
      expect(controller.platform, isA<ProcessSetupPlatform>());
      expect(controller.context.os, HostOs.linux);
      expect(controller.licenseText, 'Licence');
      expect(log.runs.single.args, ['${tmp.path}/setup/engine.sh', 'context']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an engine that gives no context ends with exit code 1', (
      tester,
    ) async {
      final host = posix();
      log.onRun = (_) => ProcessResult(1, 1, '', 'broken');
      await launch(tester, () => runSetup(const [], host));
      expect(exits, [ExitCode.badArgs]);
      expect(find.byType(SetupApp), findsNothing);
    });
  });

  group('autopilot', () {
    testWidgets('LF_SETUP_AUTOPILOT drives the setup and saves pictures', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(844, 660);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final shots = '${tmp.path}/shots';
      final host = posix(environment: {'LF_SETUP_AUTOPILOT': shots});
      log.onRun = (_) => ProcessResult(1, 0, _linuxJson, '');
      // The engine never answers, so the progress page times out.
      var tick = 0;
      await tester.runAsync(() async {
        await runSetup(
          const [],
          host,
          autopilotSettle: Duration.zero,
          autopilotPoll: const Duration(milliseconds: 1),
          autopilotTimeout: const Duration(milliseconds: 300),
        );
        final base = tester.binding.currentSystemFrameTimeStamp;
        while (exits.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 2));
          tester.binding.handleBeginFrame(
            base + Duration(milliseconds: 16 * ++tick),
          );
          tester.binding.handleDrawFrame();
        }
      });
      expect(exits, [124]);
      final names = Directory(
        shots,
      ).listSync().map((f) => f.uri.pathSegments.last).toList()..sort();
      expect(names.first, 'linux-01-welcome.png');
      expect(names, contains('linux-05-progress.png'));
      expect(names.last, 'linux-06-progress-timeout.png');
      expect(log.starts.single.args.first, endsWith('engine.sh'));
      await tester.pump(Duration(milliseconds: 16 * (tick + 1)));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('main', () {
    testWidgets('runs the setup with the replaceable host', (tester) async {
      final original = app.setupHost;
      addTearDown(() => app.setupHost = original);
      app.setupHost = windows();
      final path = contextFile(installJson);
      await launch(tester, () => app.main(['--context', path]));
      expect(find.byType(SetupApp), findsOneWidget);
      expect(exits, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
