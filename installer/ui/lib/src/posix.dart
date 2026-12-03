import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:io' as io show exit;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'context.dart';
import 'controller.dart';
import 'engine.dart';

/// Folder with the POSIX engine (`engine.sh`), `product.env`, `LICENSE.txt`
/// and, in the installer, the payload. It ships inside the setup UI bundle:
/// `Contents/Resources/setup` on macOS, `setup/` next to the executable on
/// Linux.
///
/// [executable] and [macos] default to the running process and host OS;
/// tests pass them to cover both layouts on any host.
Directory posixSetupDir({String? executable, bool? macos}) {
  final exeDir = File(executable ?? Platform.resolvedExecutable).parent;
  return (macos ?? Platform.isMacOS)
      ? Directory('${exeDir.parent.path}/Resources/setup')
      : Directory('${exeDir.path}/setup');
}

/// Runs a program to completion (`Process.run`); replaced in tests.
typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// Starts a program (`Process.start`); replaced in tests.
typedef ProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  ProcessStartMode mode,
});

/// Asks the engine for the start data (`engine.sh context`). Returns null if
/// the engine is missing or answers with something that is not a context.
Future<SetupContext?> loadPosixContext(
  Directory setupDir, {
  ProcessRunner run = Process.run,
}) async {
  final engine = File('${setupDir.path}/engine.sh');
  if (!engine.existsSync()) return null;
  try {
    final result = await run('/bin/sh', [engine.path, 'context']);
    if (result.exitCode != 0) return null;
    return SetupContext.parse(result.stdout as String);
  } on Object {
    return null;
  }
}

/// Connection to the POSIX engine (macOS, Linux): the engine runs as a child
/// process and speaks the same line protocol as the Windows engine, on
/// stdout instead of a named pipe; answers go to its stdin. No privilege
/// escalation: the engine runs with the rights of the signed-in user.
class ProcessSetupPlatform implements SetupPlatform {
  ProcessSetupPlatform({
    required this.os,
    ProcessRunner runProcess = Process.run,
    ProcessStarter startProcess = Process.start,
  }) : _run = runProcess,
       _start = startProcess {
    // Close button and Cmd+Q: the runner (macos/Runner/MainFlutterWindow.swift,
    // linux/runner/my_application.cc) keeps the window open and asks the UI,
    // same confirmation flow as on Windows.
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'closeRequested') _close.add(null);
      return null;
    });
  }

  static const MethodChannel _channel = MethodChannel('linefm_setup/native');

  final HostOs os;
  final ProcessRunner _run;
  final ProcessStarter _start;
  Process? _process;

  final StreamController<EngineEvent> _events =
      StreamController<EngineEvent>.broadcast();
  final StreamController<int> _exits = StreamController<int>.broadcast();
  final StreamController<void> _close = StreamController<void>.broadcast();

  @override
  Stream<EngineEvent> get events => _events.stream;

  @override
  Stream<int> get exits => _exits.stream;

  @override
  Stream<void> get closeRequests => _close.stream;

  @override
  Future<StartResult> start({
    required String exe,
    required List<String> args,
    required bool elevate,
  }) async {
    if (_process != null) return StartResult.failed;
    try {
      final process = await _start('/bin/sh', [exe, ...args]);
      _process = process;
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final event = EngineEvent.parse(line);
            if (event != null) _events.add(event);
          });
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => _events.add(LogEvent(line)));
      unawaited(
        process.exitCode.then((code) {
          _process = null;
          _exits.add(code);
        }),
      );
      return StartResult.ok;
    } on Object {
      return StartResult.failed;
    }
  }

  @override
  Future<bool> send(String line) async {
    final process = _process;
    if (process == null) return false;
    try {
      process.stdin.writeln(line);
      await process.stdin.flush();
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<String?> pickFolder({
    required String initial,
    required String title,
  }) async {
    try {
      final ProcessResult result;
      if (os == HostOs.macos) {
        // Values go in as arguments, never into the script text.
        result = await _run('/usr/bin/osascript', [
          '-e',
          'on run argv',
          '-e',
          'return POSIX path of (choose folder with prompt (item 1 of argv))',
          '-e',
          'end run',
          title,
        ]);
      } else {
        result = await _run('zenity', [
          '--file-selection',
          '--directory',
          '--title=$title',
          '--filename=$initial/',
        ]);
      }
      if (result.exitCode != 0) return null;
      final path = (result.stdout as String).trim();
      return path.isEmpty ? null : path;
    } on Object {
      // No folder dialog available (e.g. zenity missing): the path can
      // still be typed in.
      return null;
    }
  }

  @override
  Future<bool> launch(String exe) async {
    try {
      if (os == HostOs.macos) {
        final r = await _run('/usr/bin/open', [exe]);
        return r.exitCode == 0;
      }
      await _start(exe, const [], mode: ProcessStartMode.detached);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> windowAction(String action) async {
    try {
      await _channel.invokeMethod<void>('window', action);
    } on Object {
      // Runner without the method: nothing to do.
    }
  }

  @override
  Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    try {
      final r = await _run(os == HostOs.macos ? '/usr/bin/open' : 'xdg-open', [
        uri.toString(),
      ]);
      return r.exitCode == 0;
    } on Object {
      return false;
    }
  }
}

/// Test driver for CI (`LF_SETUP_AUTOPILOT=<folder>`): walks through every
/// step with the defaults, saves a picture of each step as rendered by the
/// real app on this OS, runs the real engine and exits with its result code.
/// Only active when the variable is set; it cannot do anything a user
/// clicking through the default path could not.
class SetupAutopilot {
  SetupAutopilot({
    required this.controller,
    required this.boundary,
    required this.outDir,
    required this.prefix,
    required this.environment,
    this.exit = io.exit,
    this.settleDelay = const Duration(milliseconds: 600),
    this.pollInterval = const Duration(milliseconds: 200),
    this.stepTimeout = const Duration(minutes: 5),
    this.encode = _encodePng,
  });

  final SetupController controller;
  final GlobalKey boundary;
  final Directory outDir;
  final String prefix;

  /// Process environment (`LF_SETUP_AUTOPILOT_*`).
  final Map<String, String> environment;

  /// Ends the process; replaced in tests.
  final void Function(int code) exit;

  /// Pause before a picture so animations are finished.
  final Duration settleDelay;

  /// How often the progress page is polled.
  final Duration pollInterval;

  /// Longest wait for the progress page to finish.
  final Duration stepTimeout;

  /// Encodes a picture as PNG; null skips it. Replaced in tests.
  final Future<ByteData?> Function(ui.Image image) encode;
  int _shot = 0;

  /// Output folder from `LF_SETUP_AUTOPILOT`; null when not set or empty.
  static String? folderFrom(Map<String, String> environment) {
    final value = environment['LF_SETUP_AUTOPILOT'];
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> run() async {
    outDir.createSync(recursive: true);
    await _settle();
    final c = controller;
    var guard = 0;
    while (guard++ < 40) {
      await _capture(c.step.name);
      switch (c.step) {
        case SetupStep.welcome:
          await c.next();
        case SetupStep.license:
          c.setLicenseAccepted(true);
          await _settle();
          await _capture('license-accepted');
          await c.next();
        case SetupStep.options:
          final scope = environment['LF_SETUP_AUTOPILOT_SCOPE'];
          if (scope == 'user' || scope == 'machine') {
            c.setScope(Scope.parse(scope));
            await _settle();
          }
          await c.next();
        case SetupStep.confirm:
          c.setDeleteUserData(
            environment['LF_SETUP_AUTOPILOT_DELETE_DATA'] == '1',
          );
          await c.next();
        case SetupStep.progress:
          if (c.runningApps != null) {
            await c.answerRunningApps(close: true);
          }
          await _waitWhile(() => c.step == SetupStep.progress);
          if (c.step == SetupStep.progress) {
            // Step timeout: a hanging progress page fails the test
            // instead of waiting forever.
            await _capture('progress-timeout');
            exit(124);
            return;
          }
          continue;
        case SetupStep.done:
          c.setLaunchAfter(false);
          await _settle();
          await _capture('done-final');
          // Engine log next to the pictures, for the CI artifact.
          await File('${outDir.path}/$prefix-engine.log')
              .writeAsString('${c.log.join('\n')}\n');
          await c.finish();
          return;
      }
      await _settle();
    }
  }

  Future<void> _waitWhile(bool Function() condition) async {
    final until = DateTime.now().add(stepTimeout);
    while (condition() && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(pollInterval);
    }
    await _settle();
  }

  Future<void> _settle() async {
    await Future<void>.delayed(settleDelay);
    await SchedulerBinding.instance.endOfFrame;
  }

  Future<void> _capture(String name) async {
    final context = boundary.currentContext;
    final object = context?.findRenderObject();
    if (context == null || object is! RenderRepaintBoundary) return;
    final image = await object.toImage(
      pixelRatio: View.of(context).devicePixelRatio,
    );
    final bytes = await encode(image);
    image.dispose();
    if (bytes == null) return;
    _shot++;
    final index = _shot.toString().padLeft(2, '0');
    await File('${outDir.path}/$prefix-$index-$name.png')
        .writeAsBytes(bytes.buffer.asUint8List());
  }
}

Future<ByteData?> _encodePng(ui.Image image) =>
    image.toByteData(format: ui.ImageByteFormat.png);
