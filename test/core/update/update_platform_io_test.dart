import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/update_platform_io.dart';
import 'package:linefm_radio/core/update/update_policy.dart';

Future<void> _eventually(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Iterable<FileSystemEntity> _updateFolders() => Directory.systemTemp
    .listSync()
    .where((e) => e.path.contains('linefm-radio-update-'));

void main() {
  test('currentDesktopTarget follows the host operating system', () {
    final expected = Platform.isWindows
        ? DesktopTarget.windows
        : Platform.isMacOS
        ? DesktopTarget.macos
        : Platform.isLinux
        ? DesktopTarget.linux
        : null;
    expect(currentDesktopTarget(), expected);
  });

  group('download sink', () {
    test('rejects names that could leave the private folder', () {
      for (final name in <String>['a/b.exe', r'a\b.exe', '.hidden', '../x']) {
        expect(
          () => createDownloadSink(name),
          throwsArgumentError,
          reason: name,
        );
      }
    });

    test('writes a .part file and renames it only on close', () async {
      final sink = createDownloadSink('setup.bin')
        ..add(utf8.encode('abc'))
        ..add(utf8.encode('def'));
      final parts = _updateFolders()
          .whereType<Directory>()
          .expand((d) => d.listSync())
          .where((f) => f.path.endsWith('setup.bin.part'));
      expect(parts, isNotEmpty);

      final path = await sink.close();
      addTearDown(() => File(path).parent.delete(recursive: true));
      expect(path.endsWith('setup.bin'), isTrue);
      expect(File(path).readAsStringSync(), 'abcdef');
      expect(File('$path.part').existsSync(), isFalse);
    });

    test('discard removes the folder with everything written', () async {
      final sink = createDownloadSink('gone.bin')..add(<int>[1, 2, 3]);
      final folder = _updateFolders()
          .whereType<Directory>()
          .firstWhere(
            (d) => d.listSync().any((f) => f.path.endsWith('gone.bin.part')),
          )
          .path;
      await sink.discard();
      expect(Directory(folder).existsSync(), isFalse);
      // A second discard is harmless.
      await sink.discard();
    });

    test('discard after close also removes the finished file', () async {
      final sink = createDownloadSink('done.bin')..add(<int>[9]);
      final path = await sink.close();
      await sink.discard();
      expect(File(path).existsSync(), isFalse);
      expect(File(path).parent.existsSync(), isFalse);
    });
  });

  group('launchInstaller', () {
    test('Windows target: a missing installer fails and is reported', () {
      final missing = '${Directory.systemTemp.path}/linefm-no-such-setup.exe';
      expect(
        () => launchInstaller(missing, DesktopTarget.windows),
        throwsA(isA<IOException>()),
      );
    });

    test(
      'macOS target: open is used, a missing tool fails elsewhere',
      () async {
        final result = launchInstaller('/nonexistent.dmg', DesktopTarget.macos);
        if (Platform.isMacOS) {
          await result;
        } else {
          await expectLater(result, throwsA(isA<IOException>()));
        }
      },
    );

    test('Linux target: a missing installer fails and is reported', () {
      final missing = '${Directory.systemTemp.path}/linefm-no-such.AppImage';
      expect(
        () => launchInstaller(missing, DesktopTarget.linux),
        throwsA(isA<IOException>()),
      );
    });

    test(
      'Linux target: the installer is made executable and started',
      () async {
        final dir = Directory.systemTemp.createTempSync('linefm-launch-');
        addTearDown(() => dir.delete(recursive: true));
        final marker = File('${dir.path}/started');
        final script = File('${dir.path}/setup.AppImage')
          ..writeAsStringSync('#!/bin/sh\necho ok > "${marker.path}"\n');
        await launchInstaller(script.path, DesktopTarget.linux);
        await _eventually(marker.existsSync);
        expect(marker.existsSync(), isTrue);
      },
      skip: Platform.isWindows ? 'needs a POSIX shell' : false,
    );
  });
}
