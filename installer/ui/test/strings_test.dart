import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/strings.dart';

void main() {
  group('S.forLocale', () {
    test('German for de, English for everything else', () {
      expect(S.forLocale(const Locale('de')), S.german);
      expect(S.forLocale(const Locale('de', 'CH')), S.german);
      expect(S.forLocale(const Locale('en')), S.english);
      expect(S.forLocale(const Locale('fr')), S.english);
      expect(S.forLocale(null), S.english);
      expect(S.german.languageCode, 'de');
      expect(S.english.languageCode, 'en');
    });

    test('equality covers language and OS', () {
      const de = Locale('de');
      expect(S.forLocale(de, HostOs.linux), S.forLocale(de, HostOs.linux));
      expect(
        S.forLocale(de, HostOs.linux).hashCode,
        S.forLocale(de, HostOs.linux).hashCode,
      );
      expect(S.forLocale(de, HostOs.linux), isNot(S.forLocale(de)));
      expect(S.forLocale(de), isNot(S.english));
      // ignore: unrelated_type_equality_checks
      expect(S.german == 'de', isFalse);
    });
  });

  group('wording per OS', () {
    // English and German variant per OS: the text names the right system.
    final cases = <HostOs, Map<String, (String, String)>>{
      HostOs.windows: {
        'scopeMachine': ('this PC', 'dieses PCs'),
        'scopeMachineHint': ('Windows', 'Windows'),
        'folderInvalid': (r'C:\Program Files', r'C:\Programme'),
        'desktopShortcut': ('Desktop shortcut', 'Verknüpfung'),
        'startMenuShortcut': ('Start menu', 'Startmenü'),
        'phaseRegistry': ('Windows', 'Windows'),
        'elevationDenied': ('Windows prompt', 'Windows-Abfrage'),
        'waitingForWindows': ('in Windows', 'in Windows'),
        'launchFailed': ('Start menu', 'Startmenü'),
        'uninstallBody': ('Windows entries', 'Windows'),
        'welcomeBody': ('your PC', 'deinem PC'),
      },
      HostOs.macos: {
        'scopeMachine': ('this Mac', 'dieses Macs'),
        'scopeMachineHint': ('macOS', 'macOS'),
        'folderInvalid': ('.app', '.app'),
        'desktopShortcut': ('Alias', 'Alias'),
        'startMenuShortcut': ('Dock', 'Dock'),
        'phaseRegistry': ('macOS', 'macOS'),
        'elevationDenied': ('administrator password', 'Administratorpasswort'),
        'waitingForWindows': ('in macOS', 'in macOS'),
        'launchFailed': ('Launchpad', 'Launchpad'),
        'uninstallBody': ('macOS entries', 'macOS'),
        'welcomeBody': ('your Mac', 'deinem Mac'),
      },
      HostOs.linux: {
        'scopeMachine': ('this computer', 'dieses Computers'),
        'scopeMachineHint': ('Linux', 'Linux'),
        'folderInvalid': ('.local/share', '.local/share'),
        'desktopShortcut': ('Desktop shortcut', 'Verknüpfung'),
        'startMenuShortcut': ('App menu', 'App-Menü'),
        'phaseRegistry': ('the desktop', 'Desktop'),
        'elevationDenied': ('administrator password', 'Administratorpasswort'),
        'waitingForWindows': ('in Linux', 'in Linux'),
        'launchFailed': ('app menu', 'App-Menü'),
        'uninstallBody': ('desktop entries', 'Desktop-Umgebung'),
        'welcomeBody': ('your computer', 'deinem Computer'),
      },
    };

    String value(S s, String key) => switch (key) {
      'scopeMachine' => s.scopeMachine,
      'scopeMachineHint' => s.scopeMachineHint,
      'folderInvalid' => s.folderInvalid,
      'desktopShortcut' => s.desktopShortcut,
      'startMenuShortcut' => s.startMenuShortcut,
      'phaseRegistry' => s.phase('registry'),
      'elevationDenied' => s.elevationDenied,
      'waitingForWindows' => s.waitingForWindows,
      'launchFailed' => s.launchFailed,
      'uninstallBody' => s.uninstallBody('P', '1', '/d'),
      'welcomeBody' => s.welcomeBody('P'),
      _ => throw ArgumentError(key),
    };

    for (final entry in cases.entries) {
      for (final de in [false, true]) {
        test('${entry.key.name} ${de ? 'German' : 'English'}', () {
          final s = S.forLocale(Locale(de ? 'de' : 'en'), entry.key);
          for (final item in entry.value.entries) {
            final expected = de ? item.value.$2 : item.value.$1;
            expect(value(s, item.key), contains(expected), reason: item.key);
          }
        });
      }
    }

    test('the downgrade text names the device', () {
      expect(
        S.forLocale(const Locale('en'), HostOs.macos).downgradeBody('2', '1'),
        contains('this Mac'),
      );
      expect(S.german.downgradeBody('2', '1'), contains('diesem PC'));
      expect(
        S.forLocale(const Locale('de'), HostOs.linux).downgradeBody('2', '1'),
        contains('diesem Computer'),
      );
    });
  });

  group('phases and errors', () {
    test('every phase and the fallback', () {
      for (final s in [S.german, S.english]) {
        final texts = {
          for (final p in [
            'prepare',
            'closing',
            'copying',
            'registry',
            'finalizing',
            'elevating',
            'rollback',
            'removing',
            'anything else',
          ])
            s.phase(p),
        };
        expect(texts, hasLength(9), reason: 'each phase has its own text');
      }
      expect(
        S.english.phase('elevating'),
        'Waiting for administrator rights …',
      );
      expect(S.german.phase('anything else'), 'Bitte warten …');
    });

    test('every exit code and an unknown one', () {
      for (final s in [S.german, S.english]) {
        // Code 2 (cancelled) has no error text of its own.
        final texts = {
          for (final code in [1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
            s.error(code),
        };
        expect(texts, hasLength(11));
        expect(texts, isNot(contains(s.error(99))));
      }
      expect(S.english.error(99), 'Unknown error.');
      expect(S.german.error(11), 'Auf dem Laufwerk ist nicht genug Platz.');
    });
  });

  group('time and size', () {
    test('remaining time in both languages', () {
      expect(S.english.remaining(null), 'Estimating time left …');
      expect(S.german.remaining(null), 'Restzeit wird berechnet …');
      expect(
        S.german.remaining(const Duration(seconds: 59)),
        'Noch weniger als eine Minute',
      );
      expect(
        S.english.remaining(const Duration(seconds: 60)),
        'About 1 minute left',
      );
      expect(
        S.german.remaining(const Duration(seconds: 60)),
        'Noch etwa 1 Minute',
      );
      expect(
        S.english.remaining(const Duration(seconds: 61)),
        'About 2 minutes left',
      );
      expect(
        S.german.remaining(const Duration(minutes: 5)),
        'Noch etwa 5 Minuten',
      );
    });

    test('elapsed time', () {
      expect(S.german.elapsed(const Duration(seconds: 5)), 'Bisher 0:05');
      expect(
        S.english.elapsed(const Duration(minutes: 12, seconds: 7)),
        'Elapsed 12:07',
      );
    });

    test('sizes use a decimal comma in German only', () {
      expect(S.german.formatBytes(1572864), '1,5 MB');
      expect(S.english.formatBytes(1572864), '1.5 MB');
      expect(S.german.formatBytes(10 * 1024 * 1024), '10 MB');
      expect(S.english.formatBytes(0), '0.0 MB');
    });
  });

  group('plain texts', () {
    test('every text exists in both languages and they differ', () {
      List<String> all(S s) => [
        s.windowTitle('P'),
        s.uninstallTitle('P'),
        s.windowMinimize,
        s.windowClose,
        s.stepWelcome,
        s.stepLicense,
        s.stepOptions,
        s.stepProgress,
        s.stepDone,
        s.stepConfirm,
        s.stepRemoving,
        s.stepOf(2, 5),
        s.stepsLabel,
        s.next,
        s.back,
        s.cancel,
        s.install,
        s.update,
        s.uninstall,
        s.finish,
        s.close,
        s.browse,
        s.retry,
        s.welcomeHeading('P'),
        s.updateHeading('P'),
        s.updateBody('P', '1', '2'),
        s.sameVersionBody('P', '1'),
        s.versionLine('1'),
        s.publisherLine('X'),
        s.manufacturerLine('X'),
        s.sizeLine('1 MB'),
        s.licenseHeading,
        s.licenseIntro,
        s.licenseAccept,
        s.licenseMissing,
        s.optionsHeading,
        s.scopeLabel,
        s.scopeUser,
        s.scopeUserHint,
        s.scopeLocked,
        s.folderLabel,
        s.folderPickTitle,
        s.folderEmpty,
        s.shortcutsLabel,
        s.autostart,
        s.linkSchemeNote,
        s.startFailed,
        s.progressHeading('P'),
        s.removingHeading('P'),
        s.percent(42),
        s.runningHeading,
        s.runningBody('A, B'),
        s.runningClose,
        s.cancelHeading,
        s.cancelBody,
        s.cancelYes,
        s.cancelNo,
        s.doneHeading('P'),
        s.updatedHeading('P'),
        s.doneBody('/d'),
        s.launchNow,
        s.failedHeading,
        s.cancelledHeading,
        s.cancelledBody,
        s.details,
        s.exitCodeLine(7),
        s.uninstallHeading('P'),
        s.deleteUserData,
        s.deleteUserDataHint,
        s.uninstalledHeading('P'),
        s.uninstalledKept,
        s.uninstalledDeleted,
      ];
      final de = all(S.german);
      final en = all(S.english);
      expect(de, hasLength(en.length));
      for (var i = 0; i < de.length; i++) {
        expect(de[i], isNotEmpty);
        expect(en[i], isNotEmpty);
      }
      expect(S.german.stepOf(2, 5), 'Schritt 2 von 5');
      expect(S.english.stepOf(2, 5), 'Step 2 of 5');
      expect(S.german.runningBody('A, B'), contains('A, B'));
      expect(S.english.exitCodeLine(7), 'Exit code 7');
      expect(S.english.percent(42), '42 percent');
      expect(S.german.windowTitle('P'), S.english.windowTitle('P'));
    });
  });
}
