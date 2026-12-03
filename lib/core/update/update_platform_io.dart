import 'dart:io';

import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

/// Desktop operating system with an installer in the release, else null
/// (Android and iOS update through their stores).
///
/// [operatingSystem] replaces `Platform.operatingSystem` in tests.
DesktopTarget? currentDesktopTarget({String? operatingSystem}) =>
    switch (operatingSystem ?? Platform.operatingSystem) {
      'windows' => DesktopTarget.windows,
      'macos' => DesktopTarget.macos,
      'linux' => DesktopTarget.linux,
      _ => null,
    };

/// Writes the download as `<name>.part` in a private temp folder and
/// renames it only after the checksum matched.
DownloadSink createDownloadSink(String fileName) => _FileSink(fileName);

class _FileSink implements DownloadSink {
  _FileSink(String fileName) {
    if (fileName.contains('/') ||
        fileName.contains(r'\') ||
        fileName.startsWith('.')) {
      throw ArgumentError.value(fileName, 'fileName');
    }
    _dir = Directory.systemTemp.createTempSync('linefm-radio-update-');
    _final = File('${_dir.path}${Platform.pathSeparator}$fileName');
    _part = File('${_final.path}.part');
    _out = _part.openSync(mode: FileMode.writeOnly);
  }

  late final Directory _dir;
  late final File _final;
  late final File _part;
  late final RandomAccessFile _out;
  bool _closed = false;

  @override
  void add(List<int> chunk) => _out.writeFromSync(chunk);

  @override
  Future<String> close() async {
    _closed = true;
    await _out.close();
    await _part.rename(_final.path);
    return _final.path;
  }

  @override
  Future<void> discard() async {
    if (!_closed) {
      _closed = true;
      try {
        await _out.close();
      } on FileSystemException {
        // already closed
      }
    }
    if (_dir.existsSync()) await _dir.delete(recursive: true);
  }
}

/// Starts a detached process; [Process.start] in production.
typedef InstallerProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  ProcessStartMode mode,
});

/// Runs a process to completion; [Process.run] in production.
typedef InstallerProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// Tool that mounts a DMG on macOS.
const String macOpenTool = '/usr/bin/open';

/// chmod on Linux, called by absolute path so that a manipulated PATH cannot
/// substitute another program (/bin is present on every merged-/usr system
/// and inside the Flatpak runtime).
const String linuxChmodTool = '/bin/chmod';

Future<Process> _startProcess(
  String executable,
  List<String> arguments, {
  ProcessStartMode mode = ProcessStartMode.normal,
}) => Process.start(executable, arguments, mode: mode);

Future<ProcessResult> _runProcess(String executable, List<String> arguments) =>
    Process.run(executable, arguments);

/// Starts the verified installer. Each installer keeps the installed
/// version until its own copy step succeeded and restores it on failure
/// (installer/windows and installer/posix); the user data stays untouched.
///
/// [start], [run], [openTool] and [chmodTool] default to the real process
/// APIs and exist so callers can run against fakes instead of host tools.
Future<void> launchInstaller(
  String path,
  DesktopTarget target, {
  InstallerProcessStarter start = _startProcess,
  InstallerProcessRunner run = _runProcess,
  String openTool = macOpenTool,
  String chmodTool = linuxChmodTool,
}) async {
  switch (target) {
    case DesktopTarget.windows:
      await start(path, const <String>[], mode: ProcessStartMode.detached);
    case DesktopTarget.macos:
      // Mounts the DMG; the user starts "LINEFM Radio Setup" from it.
      await start(openTool, <String>[path], mode: ProcessStartMode.detached);
    case DesktopTarget.linux:
      final chmod = await run(chmodTool, <String>['0700', path]);
      if (chmod.exitCode != 0) {
        throw FileSystemException('chmod failed', path);
      }
      await start(path, const <String>[], mode: ProcessStartMode.detached);
  }
}
