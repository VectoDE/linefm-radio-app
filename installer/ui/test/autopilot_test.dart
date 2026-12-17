import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/app.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:linefm_setup/src/engine.dart';
import 'package:linefm_setup/src/posix.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Engine stand-in: finishes at once, or asks about a running app first, or
/// hangs.
class ScriptedPlatform extends FakePlatform {
  bool askRunning = false;
  bool hang = false;

  void finishNow() {
    emit('log engine says hello');
    emit('result 0 /installed');
    exitsCtrl.add(0);
  }

  @override
  Future<StartResult> start({
    required String exe,
    required List<String> args,
    required bool elevate,
  }) async {
    starts.add((exe: exe, args: args, elevate: elevate));
    if (hang) return StartResult.ok;
    if (askRunning) {
      emit('running\tLINEFM Radio');
    } else {
      finishNow();
    }
    return StartResult.ok;
  }

  @override
  Future<bool> send(String line) async {
    sent.add(line);
    if (line == 'close') finishNow();
    return true;
  }
}

/// Pumps real frames while [run] works (the autopilot waits for frames and
/// writes real files, so it runs outside the fake clock).
Future<int> _drive(
  WidgetTester tester,
  Future<void> run, {
  void Function(int tick)? onTick,
}) async {
  var done = false;
  final base = tester.binding.currentSystemFrameTimeStamp;
  Object? error;
  unawaited(
    run.then(
      (_) => done = true,
      onError: (Object e) {
        error = e;
        done = true;
      },
    ),
  );
  var tick = 0;
  while (!done) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
    tester.binding.handleBeginFrame(base + Duration(milliseconds: 16 * ++tick));
    tester.binding.handleDrawFrame();
    onTick?.call(tick);
  }
  if (error != null) throw error!;
  return tick;
}

class _Run {
  _Run(this.platform, this.exits, this.dir, this.controller);
  final ScriptedPlatform platform;
  final List<int> exits;
  final Directory dir;
  final SetupController controller;

  List<String> get files {
    final names = dir.listSync().map((f) => f.uri.pathSegments.last).toList();
    return names..sort();
  }
}

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('linefm_autopilot_'));

  tearDown(() => tmp.deleteSync(recursive: true));

  Future<_Run> autopilot(
    WidgetTester tester, {
    SetupContext? context,
    Map<String, String> environment = const {},
    void Function(ScriptedPlatform platform)? prepare,
    Duration stepTimeout = const Duration(minutes: 5),
    Future<ByteData?> Function(ui.Image)? encode,
    Widget Function(GlobalKey key, Widget app) frame = _boundary,
    void Function(int tick, ScriptedPlatform platform)? onTick,
  }) async {
    tester.view.physicalSize = const Size(844, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = ScriptedPlatform();
    prepare?.call(platform);
    final exits = <int>[];
    final controller = SetupController(
      context: context ?? installContext(os: HostOs.linux),
      platform: platform,
      exit: exits.add,
      licenseText: licenseSample,
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      frame(
        key,
        SetupApp(
          controller: controller,
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        ),
      ),
    );
    final out = Directory('${tmp.path}/shots');
    final pilot = SetupAutopilot(
      controller: controller,
      boundary: key,
      outDir: out,
      prefix: 'linux',
      environment: environment,
      exit: exits.add,
      settleDelay: Duration.zero,
      pollInterval: const Duration(milliseconds: 1),
      stepTimeout: stepTimeout,
      encode: encode ?? _png,
    );
    final ticks = await tester.runAsync(
      () => _drive(
        tester,
        pilot.run(),
        onTick: onTick == null ? null : (tick) => onTick(tick, platform),
      ),
    );
    final run = _Run(platform, exits, out, controller);
    // Move the fake clock past the frames that were driven by hand.
    await tester.pump(Duration(milliseconds: 16 * (ticks! + 1)));
    await tester.pumpWidget(const SizedBox());
    return run;
  }

  group('folderFrom', () {
    test('null when missing or empty, else the folder', () {
      expect(SetupAutopilot.folderFrom(const {}), isNull);
      expect(
        SetupAutopilot.folderFrom(const {'LF_SETUP_AUTOPILOT': ''}),
        isNull,
      );
      expect(
        SetupAutopilot.folderFrom(const {'LF_SETUP_AUTOPILOT': '/tmp/shots'}),
        '/tmp/shots',
      );
    });
  });

  testWidgets('installs with the defaults and saves a picture per step', (
    tester,
  ) async {
    final run = await autopilot(tester);
    expect(run.exits, [0]);
    expect(run.files, [
      'linux-01-welcome.png',
      'linux-02-license.png',
      'linux-03-license-accepted.png',
      'linux-04-options.png',
      'linux-05-done.png',
      'linux-06-done.png',
        'linux-07-done-final.png',
      'linux-engine.log',
    ]);
    final shot = File('${run.dir.path}/linux-01-welcome.png').readAsBytesSync();
    expect(shot.sublist(1, 4), [0x50, 0x4E, 0x47], reason: 'PNG signature');
    expect(
      File('${run.dir.path}/linux-engine.log').readAsStringSync(),
      'engine says hello\n',
    );
    final args = run.platform.starts.single.args;
    expect(args.sublist(0, 3), ['install', '--scope', 'user']);
    expect(run.platform.launched, isEmpty, reason: 'launch-after is off');
  });

  testWidgets('picks the scope from the environment', (tester) async {
    for (final (value, expected) in [
      ('machine', 'machine'),
      ('user', 'user'),
      ('somewhere', 'user'),
    ]) {
      final run = await autopilot(
        tester,
        environment: {'LF_SETUP_AUTOPILOT_SCOPE': value},
      );
      expect(run.platform.starts.single.args.sublist(0, 3), [
        'install',
        '--scope',
        expected,
      ], reason: value);
      tmp.listSync().forEach((f) => f.deleteSync(recursive: true));
    }
  });

  testWidgets('uninstalls and keeps or deletes the user data', (tester) async {
    for (final (env, deletes) in [
      (<String, String>{}, false),
      ({'LF_SETUP_AUTOPILOT_DELETE_DATA': '0'}, false),
      ({'LF_SETUP_AUTOPILOT_DELETE_DATA': '1'}, true),
    ]) {
      final run = await autopilot(
        tester,
        context: uninstallContext(os: HostOs.linux),
        environment: env,
      );
      expect(run.platform.starts.single.args, [
        'uninstall',
        '--target',
        pathsFor(HostOs.linux).userDir,
        if (deletes) '--delete-user-data',
      ]);
      expect(run.files, contains('linux-01-confirm.png'));
      expect(run.exits, [0]);
      tmp.listSync().forEach((f) => f.deleteSync(recursive: true));
    }
  });

  testWidgets('closes the running app when the engine asks', (tester) async {
    final run = await autopilot(tester, prepare: (p) => p.askRunning = true);
    expect(run.platform.sent, ['close']);
    expect(run.exits, [0]);
    expect(run.files, contains('linux-engine.log'));
  });

  testWidgets('a hanging progress page ends the process with 124', (
    tester,
  ) async {
    final run = await autopilot(
      tester,
      prepare: (p) => p.hang = true,
      stepTimeout: Duration.zero,
    );
    expect(run.exits, [124]);
    expect(run.files.any((f) => f.endsWith('progress-timeout.png')), isTrue);
    expect(run.files, isNot(contains('linux-engine.log')));
  });

  testWidgets('waits on the progress page until the engine is done', (
    tester,
  ) async {
    var finished = false;
    final run = await autopilot(
      tester,
      prepare: (p) => p.hang = true,
      onTick: (tick, platform) {
        // The engine ends only after the progress page was photographed.
        final shot = File('${tmp.path}/shots/linux-05-progress.png');
        if (!finished && shot.existsSync()) {
          finished = true;
          platform.finishNow();
        }
      },
    );
    expect(run.exits, [0]);
    expect(run.files, contains('linux-05-progress.png'));
    expect(run.files, contains('linux-07-done-final.png'));
  });

  testWidgets('gives up after 40 rounds when a step cannot advance', (
    tester,
  ) async {
    const newer = Installed(
      version: '9.0.0',
      scope: Scope.user,
      dir: '/home/a/.local/share/linefm-radio',
      desktop: true,
      startMenu: true,
      autostart: false,
    );
    final run = await autopilot(
      tester,
      context: installContext(user: newer, os: HostOs.linux),
    );
    expect(run.controller.step, SetupStep.welcome);
    expect(run.exits, isEmpty);
    expect(run.platform.starts, isEmpty);
    expect(run.files, hasLength(40));
  });

  testWidgets('takes no picture without a repaint boundary', (tester) async {
    final unattached = await autopilot(tester, frame: (key, app) => app);
    expect(unattached.files, ['linux-engine.log']);
    expect(unattached.exits, [0]);
    tmp.listSync().forEach((f) => f.deleteSync(recursive: true));
    final plain = await autopilot(
      tester,
      frame: (key, app) => SizedBox(key: key, child: app),
    );
    expect(plain.files, ['linux-engine.log']);
    expect(plain.exits, [0]);
  });

  testWidgets('a picture that cannot be encoded is skipped', (tester) async {
    final run = await autopilot(tester, encode: (_) async => null);
    expect(run.files, ['linux-engine.log']);
    expect(run.exits, [0]);
  });
}

Widget _boundary(GlobalKey key, Widget app) =>
    RepaintBoundary(key: key, child: app);

Future<ByteData?> _png(ui.Image image) =>
    image.toByteData(format: ui.ImageByteFormat.png);
