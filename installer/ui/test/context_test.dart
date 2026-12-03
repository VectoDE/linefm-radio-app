import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/context.dart';

import 'support.dart';

void main() {
  group('HostOs and Scope', () {
    test('separators and families', () {
      expect(HostOs.windows.separator, r'\');
      expect(HostOs.macos.separator, '/');
      expect(HostOs.linux.separator, '/');
      expect(HostOs.windows.isPosix, isFalse);
      expect(HostOs.macos.isPosix, isTrue);
      expect(HostOs.linux.isPosix, isTrue);
    });

    test('scope parsing and engine argument', () {
      expect(Scope.parse('machine'), Scope.machine);
      expect(Scope.parse('user'), Scope.user);
      expect(Scope.parse(null), Scope.user);
      expect(Scope.parse(3), Scope.user);
      expect(Scope.machine.arg, 'machine');
      expect(Scope.user.arg, 'user');
    });
  });

  group('Installed.fromJson', () {
    test('reads every field', () {
      final i = Installed.fromJson(<String, Object?>{
        'version': '1.0.0',
        'scope': 'machine',
        'dir': r'C:\Apps',
        'desktop': true,
        'startMenu': true,
        'autostart': true,
      })!;
      expect(i.version, '1.0.0');
      expect(i.scope, Scope.machine);
      expect(i.dir, r'C:\Apps');
      expect((i.desktop, i.startMenu, i.autostart), (true, true, true));
    });

    test('only an exact true switches an option on', () {
      final i = Installed.fromJson(<String, Object?>{
        'desktop': 'yes',
        'startMenu': 1,
      })!;
      expect((i.desktop, i.startMenu, i.autostart), (false, false, false));
      expect((i.version, i.dir, i.scope), ('', '', Scope.user));
    });

    test('no object gives null', () {
      expect(Installed.fromJson(null), isNull);
      expect(Installed.fromJson('text'), isNull);
      expect(Installed.fromJson(<Object?>[]), isNull);
    });
  });

  group('SetupContext.fromJson', () {
    test('minimal document: defaults of every field', () {
      final c = SetupContext.parse('{}');
      expect(c.mode, SetupMode.install);
      expect(c.os, HostOs.windows);
      expect(c.engine, '');
      expect(c.productName, 'LINEFM Radio');
      expect(c.exeName, 'linefm_radio.exe');
      expect((c.version, c.publisher, c.manufacturer, c.url), ('', '', '', ''));
      expect(c.installedUser, isNull);
      expect(c.installedMachine, isNull);
      expect(c.defaultScope, Scope.user);
      expect((c.userDir, c.machineDir, c.target), ('', '', ''));
      expect(c.defaultDesktop, isTrue);
      expect(c.defaultStartMenu, isTrue);
      expect(c.defaultAutostart, isFalse);
      expect(c.elevated, isFalse);
      expect(c.sizeBytes, 0);
      expect(c.dirName, '');
      expect(c.folderName, 'LINEFM Radio');
    });

    test('uninstall document with installations and options', () {
      final c = SetupContext.parse('''
{"mode":"uninstall","os":"macos","engine":"/e",
 "product":{"name":"X","exe":"","dirName":"X.app"},
 "installed":{"user":{"version":"1.0.0","dir":"/u"},
              "machine":{"version":"2.0.0","scope":"machine","dir":"/m"}},
 "defaults":{"scope":"machine","desktop":false,"startMenu":false,
             "autostart":true},
 "elevated":true,"sizeBytes":"big","target":"/t"}
''');
      expect(c.mode, SetupMode.uninstall);
      expect(c.os, HostOs.macos);
      expect(c.exeName, 'linefm_radio.exe', reason: 'empty falls back');
      expect(c.folderName, 'X.app');
      expect(c.installedUser!.dir, '/u');
      expect(c.installedMachine!.scope, Scope.machine);
      expect(c.installed, same(c.installedUser), reason: 'user wins');
      expect(c.defaultScope, Scope.machine);
      expect(c.defaultDesktop, isFalse);
      expect(c.defaultStartMenu, isFalse);
      expect(c.defaultAutostart, isTrue);
      expect(c.elevated, isTrue);
      expect(c.sizeBytes, 0, reason: 'a non-number is ignored');
      expect(c.target, '/t');
    });

    test('machine installation is used when there is no user one', () {
      final c = SetupContext.parse(
        '{"installed":{"machine":{"version":"2.0.0","dir":"/m"}}}',
      );
      expect(c.installed, same(c.installedMachine));
    });

    test('installed and product that are no objects are ignored', () {
      final c = SetupContext.parse(
        '{"installed":5,"product":[],"defaults":"x"}',
      );
      expect(c.installed, isNull);
      expect(c.productName, 'LINEFM Radio');
    });

    test('the shared test document parses on every path', () {
      expect(SetupContext.parse(installJson).sizeBytes, 73400320);
    });
  });

  group('compareVersions', () {
    test('missing parts count as 0 and build metadata is ignored', () {
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('1', '1.0.1'), -1);
      expect(compareVersions('1.2.3+5', '1.2.3+9'), 0);
      expect(compareVersions('1.2.3-rc.1+5', '1.2.3-rc.1'), 0);
    });

    test('numbers before text in the core', () {
      expect(compareVersions('1.x.0', '1.1.0'), 1);
      expect(compareVersions('1.1.0', '1.x.0'), -1);
      expect(compareVersions('1.a.0', '1.b.0'), -1);
      expect(compareVersions('1.b.0', '1.a.0'), 1);
    });

    test('a release is newer than its pre-release', () {
      expect(compareVersions('1.0.0', '1.0.0-rc.1'), 1);
      expect(compareVersions('1.0.0-rc.1', '1.0.0'), -1);
      expect(compareVersions('1.0.0-rc.1', '1.0.0-rc.1'), 0);
    });

    test('pre-release identifiers: numeric, text and length', () {
      expect(compareVersions('1.0.0-rc.1', '1.0.0-rc.x'), -1);
      expect(compareVersions('1.0.0-rc.x', '1.0.0-rc.1'), 1);
      expect(compareVersions('1.0.0-alpha', '1.0.0-beta'), -1);
      expect(compareVersions('1.0.0-beta', '1.0.0-alpha'), 1);
      expect(compareVersions('1.0.0-alpha', '1.0.0-alpha.1'), -1);
      expect(compareVersions('1.0.0-alpha.1', '1.0.0-alpha'), 1);
    });
  });
}
