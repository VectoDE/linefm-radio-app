import 'dart:io';

import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

/// Desktop operating system with an installer in the release, else null
/// (Android and iOS update through their stores).
DesktopTarget? currentDesktopTarget() {
  if (Platform.isWindows) return DesktopTarget.windows;
  if (Platform.isMacOS) return DesktopTarget.macos;
  if (Platform.isLinux) return DesktopTarget.linux;
  return null;
}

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

/// Starts the verified installer. Each installer keeps the installed
/// version until its own copy step succeeded and restores it on failure
/// (installer/windows and installer/posix); the user data stays untouched.
Future<void> launchInstaller(String path, DesktopTarget target) async {
  switch (target) {
    case DesktopTarget.windows:
      await Process.start(
        path,
        const <String>[],
        mode: ProcessStartMode.detached,
      );
    case DesktopTarget.macos:
      // Mounts the DMG; the user starts "LINEFM Radio Setup" from it.
      await Process.start('/usr/bin/open', <String>[
        path,
      ], mode: ProcessStartMode.detached);
    case DesktopTarget.linux:
      final chmod = await Process.run('chmod', <String>['0700', path]);
      if (chmod.exitCode != 0) {
        throw FileSystemException('chmod failed', path);
      }
      await Process.start(
        path,
        const <String>[],
        mode: ProcessStartMode.detached,
      );
  }
}
