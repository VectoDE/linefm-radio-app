import 'dart:io';
import 'dart:typed_data';

/// The user's downloads folder: Windows `%USERPROFILE%\Downloads`, Linux
/// `XDG_DOWNLOAD_DIR` from `~/.config/user-dirs.dirs` (otherwise `~/Downloads`),
/// macOS `~/Downloads`. `null` if no folder can be determined.
///
/// [environment], [readFile], [windows] and [linux] replace the real system
/// in tests.
Directory? downloadDirectory({
  Map<String, String>? environment,
  String Function(String path)? readFile,
  bool? windows,
  bool? linux,
}) {
  final env = environment ?? Platform.environment;
  final home = (windows ?? Platform.isWindows)
      ? env['USERPROFILE']
      : env['HOME'];
  if (home == null || home.isEmpty) return null;
  if (linux ?? Platform.isLinux) {
    final xdg = _xdgDownloads(
      home,
      readFile ?? (p) => File(p).readAsStringSync(),
    );
    if (xdg != null) return Directory(xdg);
  }
  return Directory('$home${Platform.pathSeparator}Downloads');
}

String? _xdgDownloads(String home, String Function(String path) readFile) {
  try {
    final text = readFile('$home/.config/user-dirs.dirs');
    final m = RegExp(
      r'^XDG_DOWNLOAD_DIR="?([^"\n]+)"?',
      multiLine: true,
    ).firstMatch(text);
    if (m == null) return null;
    return m.group(1)!.replaceAll(r'$HOME', home);
  } on Object {
    return null;
  }
}

/// Free file name: appends " (1)", " (2)" ... instead of overwriting.
String uniqueFileName(String fileName, bool Function(String name) exists) {
  if (!exists(fileName)) return fileName;
  final dot = fileName.lastIndexOf('.');
  final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
  final ext = dot > 0 ? fileName.substring(dot) : '';
  for (var i = 1; i < 1000; i++) {
    final candidate = '$stem ($i)$ext';
    if (!exists(candidate)) return candidate;
  }
  return fileName;
}

/// Writes the file to the downloads folder (creating it if needed) and
/// returns the full path.
Future<String> saveToDownloadFolder(
  String fileName,
  Uint8List bytes, {
  Directory? into,
  Map<String, String>? environment,
}) async {
  final dir = into ?? downloadDirectory(environment: environment);
  if (dir == null) {
    throw const FileSystemException('Downloads folder not found');
  }
  await dir.create(recursive: true);
  final name = uniqueFileName(
    fileName,
    (n) => File('${dir.path}${Platform.pathSeparator}$n').existsSync(),
  );
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Only available in the browser.
void triggerBrowserDownload(String fileName, Uint8List bytes, String mime) =>
    throw UnsupportedError('No browser download available.');
