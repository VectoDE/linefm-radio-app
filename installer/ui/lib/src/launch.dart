import 'dart:async';
import 'dart:io';
import 'dart:io' as io show exit;

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'context.dart';
import 'controller.dart';
import 'engine.dart';
import 'posix.dart';

/// What the launcher needs from the running process. [SetupHost.system] is
/// the real one; tests build their own so both OS paths run on any host.
class SetupHost {
  SetupHost({
    required this.setupDir,
    required this.executableDir,
    required this.environment,
    required this.exit,
    this.runProcess = Process.run,
    this.startProcess = Process.start,
  });

  /// The host of this process.
  factory SetupHost.system() {
    return SetupHost(
      setupDir: Platform.isWindows ? null : posixSetupDir(),
      executableDir: File(Platform.resolvedExecutable).parent,
      environment: Platform.environment,
      exit: io.exit,
    );
  }

  /// Folder with `engine.sh`, `product.env` and `LICENSE.txt`; null on
  /// Windows.
  final Directory? setupDir;

  /// macOS and Linux (engine runs as a child process) instead of Windows.
  bool get posix => setupDir != null;

  /// Folder of the executable; on Windows the packer puts `LICENSE.txt` here.
  final Directory executableDir;

  /// Process environment (`LF_SETUP_AUTOPILOT*`).
  final Map<String, String> environment;

  /// Ends the process with an exit code.
  final void Function(int code) exit;

  /// Runs and starts programs (POSIX engine, folder dialog, opener).
  final ProcessRunner runProcess;
  final ProcessStarter startProcess;
}

/// Starts the setup UI.
/// - Windows: only started by the setup stub, `linefm_setup.exe --context
///   PATH` (PATH = context.json).
/// - macOS and Linux: started directly (installer app, AppImage or the kept
///   uninstaller); the start data comes from `engine.sh context`.
Future<void> runSetup(
  List<String> args,
  SetupHost host, {
  Duration autopilotSettle = const Duration(milliseconds: 600),
  Duration autopilotPoll = const Duration(milliseconds: 200),
  Duration autopilotTimeout = const Duration(minutes: 5),
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final setupDir = host.setupDir;
  SetupContext? setup;
  if (setupDir != null) {
    setup = await loadPosixContext(setupDir, run: host.runProcess);
  } else {
    final contextPath = _argValue(args, '--context');
    if (contextPath != null) {
      try {
        setup = SetupContext.parse(await File(contextPath).readAsString());
      } on Object {
        setup = null;
      }
    }
  }
  if (setup == null) {
    // Started directly or context damaged: the stub then shows a hint about
    // the silent installation (exit code 1 = parameters).
    host.exit(ExitCode.badArgs);
    return;
  }
  final controller = SetupController(
    context: setup,
    platform: host.posix
        ? ProcessSetupPlatform(
            os: setup.os,
            runProcess: host.runProcess,
            startProcess: host.startProcess,
          )
        : NativeSetupPlatform(),
    exit: host.exit,
    licenseText: await _readLicense(setupDir ?? host.executableDir),
  );
  final autopilot = SetupAutopilot.folderFrom(host.environment);
  final boundary = GlobalKey();
  runApp(
    RepaintBoundary(
      key: boundary,
      child: SetupApp(controller: controller),
    ),
  );
  if (autopilot != null) {
    unawaited(
      SetupAutopilot(
        controller: controller,
        boundary: boundary,
        outDir: Directory(autopilot),
        prefix: setup.os.name,
        environment: host.environment,
        exit: host.exit,
        settleDelay: autopilotSettle,
        pollInterval: autopilotPoll,
        stepTimeout: autopilotTimeout,
      ).run(),
    );
  }
}

String? _argValue(List<String> args, String name) {
  final i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

/// LICENSE.txt lies next to the UI (Windows: the packer puts it there) or in
/// the setup folder (macOS, Linux).
Future<String?> _readLicense(Directory dir) async {
  try {
    final text = await File('${dir.path}${Platform.pathSeparator}LICENSE.txt')
        .readAsString();
    return text.trim().isEmpty ? null : text;
  } on Object {
    return null;
  }
}
