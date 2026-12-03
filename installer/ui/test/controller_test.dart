import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:linefm_setup/src/engine.dart';

import 'support.dart';

const Installed _old = Installed(
  version: '1.1.0',
  scope: Scope.machine,
  dir: r'C:\Program Files\LINEFM Radio',
  desktop: false,
  startMenu: false,
  autostart: true,
);

void main() {
  late FakePlatform platform;
  late List<int> exits;
  late DateTime now;

  SetupController make({
    SetupContext? context,
    HostOs os = HostOs.windows,
    Installed? user,
    Installed? machine,
    String? licenseText,
  }) {
    platform = FakePlatform();
    exits = [];
    now = DateTime(2026);
    return SetupController(
      context: context ?? installContext(user: user, machine: machine, os: os),
      platform: platform,
      exit: exits.add,
      licenseText: licenseText,
      clock: () => now,
    );
  }

  /// Context with other defaults than the shared test context.
  SetupContext custom({
    Scope scope = Scope.user,
    Installed? user,
    String exe = 'linefm_radio.exe',
    String version = '1.2.0',
    HostOs os = HostOs.windows,
  }) {
    final base = installContext(os: os);
    return SetupContext(
      mode: SetupMode.install,
      os: os,
      dirName: base.dirName,
      engine: base.engine,
      productName: base.productName,
      version: version,
      publisher: base.publisher,
      exeName: exe,
      url: base.url,
      installedUser: user,
      installedMachine: null,
      defaultScope: scope,
      userDir: base.userDir,
      machineDir: base.machineDir,
      defaultDesktop: true,
      defaultStartMenu: true,
      defaultAutostart: false,
      elevated: false,
      sizeBytes: 0,
      target: '',
    );
  }

  group('start values', () {
    test('defaults of the context without an installation', () {
      final c = make();
      expect((c.scope, c.dir), (Scope.user, pathsFor(HostOs.windows).userDir));
      expect((c.desktop, c.startMenu, c.autostart), (true, true, false));
      expect(c.licenseAccepted, isFalse);
      expect(c.launchAfter, isTrue);
      expect(c.isUpdate, isFalse);
      expect(c.isDowngrade, isFalse);
      expect(c.isSameVersion, isFalse);
      expect(c.locationLocked, isFalse);
    });

    test('machine as default scope uses the machine folder', () {
      final c = make(context: custom(scope: Scope.machine));
      expect(c.scope, Scope.machine);
      expect(c.dir, pathsFor(HostOs.windows).machineDir);
    });

    test('an installation brings scope, folder and options along', () {
      final c = make(machine: _old);
      expect(c.scope, Scope.machine);
      expect(c.dir, _old.dir);
      expect((c.desktop, c.startMenu, c.autostart), (false, false, true));
      expect(c.isUpdate, isTrue);
      expect(c.locationLocked, isTrue);
      expect(c.isSameVersion, isFalse);
    });

    test('an installation without a folder falls back to the default', () {
      const noDir = Installed(
        version: '1.1.0',
        scope: Scope.user,
        dir: '',
        desktop: true,
        startMenu: true,
        autostart: false,
      );
      final c = make(user: noDir);
      expect(c.dir, pathsFor(HostOs.windows).userDir);
    });

    test('same version is recognised, an older offer is a downgrade', () {
      const same = Installed(
        version: '1.2.0',
        scope: Scope.user,
        dir: r'C:\x',
        desktop: true,
        startMenu: true,
        autostart: false,
      );
      expect(make(user: same).isSameVersion, isTrue);
      expect(make(user: same).isDowngrade, isFalse);
    });

    test('the clock defaults to the real time', () async {
      final c = SetupController(
        context: installContext(),
        platform: FakePlatform(),
        exit: (_) {},
      );
      expect(c.elapsed, Duration.zero);
      c.goTo(SetupStep.options);
      await c.next();
      expect(c.elapsed, lessThan(const Duration(seconds: 5)));
      expect(c.elapsed, greaterThanOrEqualTo(Duration.zero));
    });
  });

  group('steps and navigation', () {
    test('step lists and index', () {
      final i = make();
      expect(i.steps, hasLength(5));
      expect(i.stepIndex, 0);
      final u = make(context: uninstallContext());
      expect(u.steps, [SetupStep.confirm, SetupStep.progress, SetupStep.done]);
      expect(u.step, SetupStep.confirm);
      expect(u.isUninstall, isTrue);
    });

    test('canGoNext per step', () {
      final c = make();
      expect(c.canGoNext, isTrue);
      c.goTo(SetupStep.license);
      expect(c.canGoNext, isFalse);
      c.setLicenseAccepted(true);
      expect(c.canGoNext, isTrue);
      c.goTo(SetupStep.options);
      expect(c.canGoNext, isTrue);
      c.setDir('');
      expect(c.canGoNext, isFalse);
      c.goTo(SetupStep.progress);
      expect(c.canGoNext, isFalse);
      c.goTo(SetupStep.done);
      expect(c.canGoNext, isTrue);
      expect(make(context: uninstallContext()).canGoNext, isTrue);
    });

    test('back only from licence and options', () {
      final c = make();
      expect(c.canGoBack, isFalse);
      c.back();
      expect(c.step, SetupStep.welcome);
      c.goTo(SetupStep.options);
      expect(c.canGoBack, isTrue);
      c.back();
      expect(c.step, SetupStep.license);
      c.back();
      expect(c.step, SetupStep.welcome);
      c.goTo(SetupStep.progress);
      expect(c.canGoBack, isFalse);
    });

    test('next does nothing when blocked or on the progress page', () async {
      final c = make();
      c.goTo(SetupStep.license);
      await c.next();
      expect(c.step, SetupStep.license, reason: 'licence not accepted');
      c.goTo(SetupStep.progress);
      await c.next();
      expect(c.step, SetupStep.progress);
      expect(platform.starts, isEmpty);
    });

    test('next on the last page finishes with the result code', () async {
      final c = make();
      c.goTo(SetupStep.done);
      c.resultCode = ExitCode.failed;
      await c.next();
      expect(exits, [3]);
      expect(platform.launched, isEmpty);
    });

    test('every setter notifies listeners', () {
      final c = make();
      var notified = 0;
      c.addListener(() => notified++);
      c
        ..setDesktop(false)
        ..setStartMenu(false)
        ..setAutostart(true)
        ..setLicenseAccepted(true)
        ..setDeleteUserData(true)
        ..setLaunchAfter(false);
      expect(notified, 6);
      expect((c.desktop, c.startMenu, c.autostart), (false, false, true));
      expect(
        (c.licenseAccepted, c.deleteUserData, c.launchAfter),
        (true, true, false),
      );
    });

    test('scope and folder rules', () {
      final c = make();
      var notified = 0;
      c.addListener(() => notified++);
      c.setScope(Scope.user);
      expect(notified, 0, reason: 'same scope');
      c.optionsError = 'start';
      c.setScope(Scope.machine);
      expect(c.optionsError, isNull);
      expect(c.dir, pathsFor(HostOs.windows).machineDir);
      c.setDir(r'D:\Mine');
      c.setScope(Scope.user);
      expect(c.dir, r'D:\Mine', reason: 'typed folder is kept');
      final locked = make(machine: _old);
      locked.setDir(r'D:\Other');
      expect(locked.dir, _old.dir);
    });
  });

  group('validateDir', () {
    test('Windows paths', () {
      final c = make();
      expect(c.validateDir('  '), 'empty');
      expect(c.validateDir(r'C:\Apps\LINEFM'), isNull);
      expect(c.validateDir(r'  C:\Apps\LINEFM  '), isNull);
      expect(c.validateDir(r'Apps\LINEFM'), 'invalid');
      expect(c.validateDir('C:/Apps'), 'invalid');
      expect(c.validateDir('C:\\${'a' * 200}'), 'invalid');
      expect(c.validateDir(r'C:\a\..\b'), 'invalid');
      for (final ch in ['<', '>', '"', '|', '?', '*']) {
        expect(c.validateDir('C:\\a${ch}b'), 'invalid', reason: ch);
      }
    });

    test('POSIX paths', () {
      final c = make(os: HostOs.linux);
      expect(c.validateDir('/opt/linefm'), isNull);
      expect(c.validateDir('opt/linefm'), 'invalid');
      expect(c.validateDir('/${'a' * 401}'), 'invalid');
      expect(c.validateDir('/home/../etc'), 'invalid');
      expect(c.validateDir('/home/a/..'), 'invalid');
      expect(c.validateDir('/home/a/b\x01c'), 'invalid');
      expect(c.validateDir('/home/a/b\x7fc'), 'invalid');
      for (final ch in ['"', '`', r'$', r'\']) {
        expect(c.validateDir('/home/a/b${ch}c'), 'invalid', reason: ch);
      }
      expect(c.validateDir('/home'), 'invalid', reason: 'one segment only');
      expect(c.validateDir('//'), 'invalid');
      final m = make(os: HostOs.macos);
      expect(m.validateDir('/Applications/Radio.app'), isNull);
      expect(m.validateDir('/Applications/Radio'), 'invalid');
    });
  });

  group('engine arguments and start', () {
    test('installation arguments follow the options', () {
      final c = make();
      c
        ..setDesktop(false)
        ..setStartMenu(false)
        ..setAutostart(true)
        ..setDir(r'  D:\Apps\Radio  ');
      expect(c.engineArgs(), [
        'install',
        '--scope',
        'user',
        '--dir',
        r'D:\Apps\Radio',
        '--desktop',
        '0',
        '--startmenu',
        '0',
        '--autostart',
        '1',
      ]);
    });

    test('an update has no folder argument', () {
      final c = make(machine: _old);
      expect(c.engineArgs(), [
        'install',
        '--scope',
        'machine',
        '--desktop',
        '0',
        '--startmenu',
        '0',
        '--autostart',
        '1',
      ]);
    });

    test('uninstall never needs elevation', () async {
      final c = make(context: uninstallContext());
      expect(c.needsElevation, isFalse);
      c.scope = Scope.machine;
      expect(c.needsElevation, isFalse);
    });

    test('a start that fails goes back with an error', () async {
      final c = make();
      c.goTo(SetupStep.options);
      platform.startResult = StartResult.failed;
      await c.next();
      expect(c.step, SetupStep.options);
      expect(c.optionsError, 'start');
      expect(c.running, isFalse);
      expect(c.waitingForElevation, isFalse);
    });

    test('elevation is awaited until the engine says hello', () async {
      final c = make();
      c.goTo(SetupStep.options);
      c.setScope(Scope.machine);
      final done = c.next();
      final seenWaiting = c.waitingForElevation;
      await done;
      expect(seenWaiting, isTrue);
      expect(c.waitingForElevation, isFalse);
      c.waitingForElevation = true;
      platform.emit('hello 1');
      expect(c.waitingForElevation, isFalse);
    });

    test('a new start clears the previous result', () async {
      final c = make();
      c.goTo(SetupStep.options);
      c.resultCode = 3;
      c.resultMessage = 'old';
      c.progressDone = 5;
      await c.next();
      expect((c.resultCode, c.resultMessage, c.progressDone), (null, '', 0));
      expect(c.phase, 'prepare');
      expect(c.running, isTrue);
    });
  });

  group('engine events', () {
    late SetupController c;

    setUp(() async {
      c = make();
      c.goTo(SetupStep.options);
      await c.next();
    });

    test('phase, log and result', () {
      platform
        ..emit('phase copying')
        ..emit('log one')
        ..emit(r'result 0 C:\Apps');
      expect(c.phase, 'copying');
      expect(c.log, ['one']);
      expect((c.resultCode, c.resultMessage), (0, r'C:\Apps'));
    });

    test('the log keeps the last 500 lines', () {
      for (var i = 0; i < 503; i++) {
        platform.emit('log line $i');
      }
      expect(c.log, hasLength(500));
      expect(c.log.first, 'line 3');
      expect(c.log.last, 'line 502');
    });

    test('a running app without a name is called LINEFM Radio', () {
      platform.emit('running');
      expect(c.runningApps, ['LINEFM Radio']);
      platform.emit('running\tA\tB');
      expect(c.runningApps, ['A', 'B']);
    });

    test('the answer to a running app goes to the engine', () async {
      platform.emit('running');
      await c.answerRunningApps(close: false);
      expect(platform.sent, ['keep']);
      expect(c.runningApps, isNull);
    });

    test('the exit keeps a result that was already reported', () {
      platform.emit('result 11 full');
      platform.exitsCtrl.add(3);
      expect(c.resultCode, 11);
      expect(c.step, SetupStep.done);
      expect(c.running, isFalse);
      expect(c.runningApps, isNull);
    });

    test('cancel needs a running engine', () async {
      platform.exitsCtrl.add(0);
      await c.cancelRunning();
      expect(platform.sent, isEmpty);
    });

    test('quit waits while the engine runs', () {
      c.quit();
      expect(exits, isEmpty);
    });

    test('quit uses the result code when there is one', () {
      platform.emit('result 11 full');
      platform.exitsCtrl.add(11);
      c.quit();
      expect(exits, [11]);
    });
  });

  group('progress', () {
    late SetupController c;

    setUp(() async {
      c = make();
      c.goTo(SetupStep.options);
      await c.next();
    });

    test('without data: unknown, after the result: full', () {
      expect(c.progress, isNull);
      expect(c.remaining, isNull);
      platform.emit('progress 5 0');
      expect(c.progress, isNull, reason: 'total 0 is ignored');
      platform.emit('result 0 ok');
      expect(c.progress, 1);
    });

    test('a failed run does not show 100 %', () {
      platform.emit('progress 100 100');
      platform.emit('result 3 broken');
      expect(c.progress, 0.99);
    });

    test('remaining time needs rate, 2 % and 2 seconds', () {
      platform.emit('progress 10 100');
      expect(c.remaining, isNull, reason: 'one sample has no rate');
      now = now.add(const Duration(milliseconds: 300));
      platform.emit('progress 20 100');
      expect(c.remaining, isNull, reason: 'samples closer than 0.5 s');
      now = now.add(const Duration(seconds: 1));
      platform.emit('progress 30 100');
      expect(c.remaining, isNull, reason: 'under 2 seconds elapsed');
      now = now.add(const Duration(seconds: 2));
      platform.emit('progress 40 100');
      expect(c.remaining, isNotNull);
    });

    test('too small a share gives no estimate', () {
      platform.emit('progress 1 1000');
      now = now.add(const Duration(seconds: 3));
      platform.emit('progress 15 1000');
      expect(c.progress, closeTo(0.015, 1e-9));
      expect(c.remaining, isNull);
    });

    test('no movement gives no estimate', () {
      platform.emit('progress 50 100');
      now = now.add(const Duration(seconds: 3));
      platform.emit('progress 50 100');
      expect(c.remaining, isNull);
    });

    test('more than a day left gives no estimate', () {
      platform.emit('progress 500000000 1000000000');
      now = now.add(const Duration(seconds: 3));
      platform.emit('progress 500000001 1000000000');
      expect(c.remaining, isNull);
    });

    test('the rate is smoothed over samples', () {
      platform.emit('progress 10 100');
      now = now.add(const Duration(seconds: 1));
      platform.emit('progress 20 100');
      now = now.add(const Duration(seconds: 1));
      platform.emit('progress 40 100');
      now = now.add(const Duration(seconds: 1));
      // First rate 0.10/s, then 0.20/s: 0.3 * 0.20 + 0.7 * 0.10 = 0.13/s.
      expect(c.remaining, const Duration(seconds: 5));
    });
  });

  group('result and launch', () {
    Future<SetupController> finished(
      SetupController c, {
      String result = r'result 0 C:\Apps\LINEFM Radio',
    }) async {
      c.goTo(SetupStep.options);
      await c.next();
      platform.emit(result);
      platform.exitsCtrl.add(0);
      return c;
    }

    test('launches the installed app and exits with 0', () async {
      final c = await finished(make());
      expect(c.succeeded, isTrue);
      expect(c.installedDir, r'C:\Apps\LINEFM Radio');
      expect(await c.finish(), isTrue);
      expect(platform.launched, [r'C:\Apps\LINEFM Radio\linefm_radio.exe']);
      expect(exits, [0]);
    });

    test('a folder with a trailing separator gets no second one', () async {
      final c = await finished(make(), result: r'result 0 C:\Apps\');
      expect(c.installedExe, r'C:\Apps\linefm_radio.exe');
    });

    test('a failed launch is reported and the setup still ends', () async {
      final c = await finished(make());
      platform.launchResult = false;
      expect(await c.finish(), isFalse);
      expect(exits, [0]);
    });

    test('no launch when it is switched off', () async {
      final c = await finished(make());
      c.setLaunchAfter(false);
      expect(await c.finish(), isTrue);
      expect(platform.launched, isEmpty);
      expect(exits, [0]);
    });

    test('no launch after a failure, which keeps its code', () async {
      final c = await finished(make(), result: 'result 3 broken');
      expect(c.succeeded, isFalse);
      expect(await c.finish(), isTrue);
      expect(platform.launched, isEmpty);
      expect(exits, [3]);
    });

    test('no launch after an uninstall', () async {
      final c = make(context: uninstallContext());
      await c.next();
      platform.emit('result 0 ');
      platform.exitsCtrl.add(0);
      await c.finish();
      expect(platform.launched, isEmpty);
      expect(exits, [0]);
    });

    test('after a failure the engine message is not a folder', () async {
      final c = await finished(make(), result: 'result 3 Disk is full');
      expect(c.installedDir, c.dir);
      expect(c.installedExe, '${c.dir}\\linefm_radio.exe');
    });

    test('finish without a result is a cancellation', () async {
      final c = make();
      expect(await c.finish(), isTrue);
      expect(exits, [ExitCode.cancelled]);
    });

    test(
      'installedExe without a result uses the installed or chosen folder',
      () {
        final fresh = make();
        expect(fresh.installedExe, '${fresh.dir}\\linefm_radio.exe');
        final update = make(machine: _old);
        expect(update.installedExe, '${_old.dir}\\linefm_radio.exe');
        expect(update.installedDir, _old.dir);
      },
    );

    test('a bundle is opened itself, other systems use their separator', () {
      final mac = make(os: HostOs.macos);
      expect(mac.installedExe, mac.dir);
      final linux = make(os: HostOs.linux);
      expect(linux.installedExe, '${linux.dir}/linefm_radio');
      final slash = make(
        context: custom(os: HostOs.linux, exe: 'x'),
      );
      slash.dir = '/opt/app/';
      expect(slash.installedExe, '/opt/app/x');
    });
  });

  group('browse', () {
    test('nothing picked changes nothing', () async {
      final c = make();
      final before = c.dir;
      platform.folder = null;
      await c.browse('t');
      platform.folder = '';
      await c.browse('t');
      expect(c.dir, before);
    });

    test('appends the product folder unless it is already there', () async {
      final c = make();
      platform.folder = r'D:\Apps\';
      await c.browse('t');
      expect(c.dir, r'D:\Apps\LINEFM Radio');
      platform.folder = r'D:\apps\linefm radio';
      await c.browse('t');
      expect(c.dir, r'D:\apps\linefm radio');
    });

    test('a root folder keeps its separator', () async {
      final c = make(os: HostOs.linux);
      platform.folder = '/';
      await c.browse('t');
      expect(c.dir, '/linefm-radio');
    });
  });

  test('dispose stops listening to the platform', () async {
    final c = make();
    c.dispose();
    platform.emit('phase copying');
    platform.exitsCtrl.add(0);
    expect(c.phase, 'prepare');
    expect(c.step, SetupStep.welcome);
  });
}
