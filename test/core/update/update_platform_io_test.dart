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

class _FakeProcess implements Process {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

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
      'macOS target: the DMG is handed to the open tool, detached',
      () async {
        final calls = <(String, List<String>, ProcessStartMode)>[];
        await launchInstaller(
          '/tmp/LINEFM.dmg',
          DesktopTarget.macos,
          start: (exe, args, {mode = ProcessStartMode.normal}) async {
            calls.add((exe, args, mode));
            return _FakeProcess();
          },
        );
        expect(calls, hasLength(1));
        expect(calls.single.$1, macOpenTool);
        expect(calls.single.$2, <String>['/tmp/LINEFM.dmg']);
        expect(calls.single.$3, ProcessStartMode.detached);
      },
    );

    test('macOS target: a missing open tool fails with an IOException', () {
      expect(
        () => launchInstaller(
          '/nonexistent.dmg',
          DesktopTarget.macos,
          openTool: '${Directory.systemTemp.path}/linefm-no-such-open-tool',
        ),
        throwsA(isA<IOException>()),
      );
    });

    test(
      'Windows target: the setup starts detached without arguments',
      () async {
        final calls = <(String, List<String>, ProcessStartMode)>[];
        await launchInstaller(
          r'C:\tmp\setup.exe',
          DesktopTarget.windows,
          start: (exe, args, {mode = ProcessStartMode.normal}) async {
            calls.add((exe, args, mode));
            return _FakeProcess();
          },
        );
        expect(calls.single.$1, r'C:\tmp\setup.exe');
        expect(calls.single.$2, isEmpty);
        expect(calls.single.$3, ProcessStartMode.detached);
      },
    );

    test('Linux target: chmod is called by absolute path', () {
      expect(linuxChmodTool, '/bin/chmod');
      expect(linuxChmodTool, startsWith('/'));
    });

    test('Linux target: chmod runs first, a failing chmod aborts', () async {
      final order = <String>[];
      await launchInstaller(
        '/tmp/setup.AppImage',
        DesktopTarget.linux,
        run: (exe, args) async {
          order.add('$exe ${args.join(' ')}');
          return ProcessResult(1, 0, '', '');
        },
        start: (exe, args, {mode = ProcessStartMode.normal}) async {
          order.add('start $exe');
          return _FakeProcess();
        },
      );
      expect(order, <String>[
        '/bin/chmod 0700 /tmp/setup.AppImage',
        'start /tmp/setup.AppImage',
      ]);
      var started = false;
      await expectLater(
        launchInstaller(
          '/tmp/setup.AppImage',
          DesktopTarget.linux,
          run: (exe, args) async => ProcessResult(1, 1, '', 'denied'),
          start: (exe, args, {mode = ProcessStartMode.normal}) async {
            started = true;
            return _FakeProcess();
          },
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(started, isFalse);
    });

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
