import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_platform.dart' as platform;
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/features/update/update_controller.dart';

import '../../core/update/update_signing_fixture.dart';
import '../../support/in_memory_prefs_store.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download/v0.3.0';
const String _name = 'linefm-radio-0.3.0-windows-x64-setup.exe';
final List<int> _payload = utf8.encode('setup');

class _Sink implements DownloadSink {
  bool discarded = false;
  @override
  void add(List<int> chunk) {}
  @override
  Future<String> close() async => 'C:/tmp/$_name';
  @override
  Future<void> discard() async => discarded = true;
}

int _ok() => 200;

/// GitHub fake. [apiStatus] other than 200 breaks the listing, [body]
/// replaces the installer bytes.
MockClient _github(
  List<Uri> calls, {
  int Function() apiStatus = _ok,
  List<int>? body,
  String? sums,
}) => MockClient((r) async {
  calls.add(r.url);
  if (r.url.host == 'api.github.com') {
    if (apiStatus() != 200) return http.Response('x', apiStatus());
    return http.Response(
      jsonEncode(<Object?>[
        <String, Object?>{
          'tag_name': 'v0.3.0',
          'draft': false,
          'assets': <Object?>[
            <String, Object?>{
              'name': _name,
              'browser_download_url': '$_dl/$_name',
              'size': _payload.length,
            },
            <String, Object?>{
              'name': 'SHA256SUMS.txt',
              'browser_download_url': '$_dl/SHA256SUMS.txt',
              'size': 100,
            },
            <String, Object?>{
              'name': 'SHA256SUMS.txt.sig',
              'browser_download_url': '$_dl/SHA256SUMS.txt.sig',
              'size': 64,
            },
          ],
        },
      ]),
      200,
    );
  }
  final sumsText = sums ?? '${sha256.convert(_payload)}  $_name\n';
  if (r.url.path.endsWith('SHA256SUMS.txt.sig')) {
    return http.Response.bytes(
      await signWithTestKey(utf8.encode(sumsText)),
      200,
    );
  }
  if (r.url.path.endsWith('SHA256SUMS.txt')) {
    return http.Response(sumsText, 200);
  }
  return http.Response.bytes(body ?? _payload, 200);
});

/// Answers every check at once, so fake time alone drives the timer test.
class _CountingService extends UpdateService {
  _CountingService() : super(MockClient((_) async => http.Response('', 500)));

  int checks = 0;

  @override
  Future<UpdateCandidate?> check({
    required SemVer running,
    required UpdateChannel channel,
    required DesktopTarget target,
  }) async {
    checks++;
    return null;
  }
}

ProviderContainer _container({
  required MockClient client,
  UpdateService? service,
  AppConfig config = const AppConfig(appVersion: '0.2.0', updaterEnabled: true),
  DownloadSink Function(String)? sink,
  Future<void> Function(String, DesktopTarget)? launcher,
}) {
  final c = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(InMemoryPrefsStore()),
      appConfigProvider.overrideWithValue(config),
      updateTargetProvider.overrideWithValue(DesktopTarget.windows),
      updateServiceProvider.overrideWithValue(
        service ??
            UpdateService(client, publicKeys: <List<int>>[testUpdatePublicKey]),
      ),
      updateSinkFactoryProvider.overrideWithValue(sink ?? (_) => _Sink()),
      updateLauncherProvider.overrideWithValue(
        launcher ?? (path, target) async {},
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('without overrides the platform implementations are used', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(updateServiceProvider), isNull);
    expect(c.read(updateTargetProvider), platform.currentDesktopTarget());
    expect(
      identical(c.read(updateLauncherProvider), platform.launchInstaller),
      isTrue,
    );
    expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
    final sink = c.read(updateSinkFactoryProvider)('probe.bin');
    await sink.discard();
  });

  testWidgets('background check: 20 s after start, then every 12 hours', (
    tester,
  ) async {
    final service = _CountingService();
    final c = _container(client: _github(<Uri>[]), service: service);
    final phases = <UpdatePhase>[];
    c.listen(updateControllerProvider, (_, next) => phases.add(next.phase));
    expect(c.read(updateControllerProvider).phase, UpdatePhase.idle);

    await tester.pump(
      UpdateController.firstCheckDelay - const Duration(seconds: 1),
    );
    expect(service.checks, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(service.checks, 1);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.upToDate);

    await tester.pump(UpdateController.interval);
    expect(service.checks, 2);
    expect(phases, <UpdatePhase>[
      UpdatePhase.checking,
      UpdatePhase.upToDate,
      UpdatePhase.checking,
      UpdatePhase.upToDate,
    ]);

    c.dispose();
    await tester.pump(UpdateController.interval * 2);
    expect(service.checks, 2, reason: 'no timer survives the controller');
  });

  testWidgets('a background find is marked automatic', (tester) async {
    final c = _container(client: _github(<Uri>[]));
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(autoInstallUpdates: false));
    await tester.runAsync(
      () => c.read(updateControllerProvider.notifier).checkNow(manual: false),
    );
    final s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.available);
    expect(s.automatic, isTrue);
  });

  test('manual check is not marked as automatic', () async {
    final c = _container(client: _github(<Uri>[]));
    await c.read(updateControllerProvider.notifier).checkNow();
    expect(c.read(updateControllerProvider).automatic, isFalse);
  });

  test(
    'download reports progress up to the full size, then is ready',
    () async {
      final c = _container(client: _github(<Uri>[]));
      final phases = <(UpdatePhase, double?)>[];
      c.listen(
        updateControllerProvider,
        (_, next) => phases.add((next.phase, next.progress)),
      );
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      await n.download();
      expect(phases, contains((UpdatePhase.downloading, 0.0)));
      expect(phases, contains((UpdatePhase.downloading, 1.0)));
      final s = c.read(updateControllerProvider);
      expect(s.phase, UpdatePhase.ready);
      expect(s.path, 'C:/tmp/$_name');
    },
  );

  group('failures end in "failed", nothing is installed', () {
    test('check: GitHub answers with an error status', () async {
      final c = _container(client: _github(<Uri>[], apiStatus: () => 503));
      await c.read(updateControllerProvider.notifier).checkNow();
      final s = c.read(updateControllerProvider);
      expect(s.phase, UpdatePhase.failed);
      expect(s.failure, UpdateFailure.network);
      expect(s.version, isNull);
    });

    test(
      'download: wrong checksum keeps the version, sink is discarded',
      () async {
        final sink = _Sink();
        final launched = <String>[];
        final c = _container(
          client: _github(<Uri>[], body: utf8.encode('other')),
          sink: (_) => sink,
          launcher: (path, _) async => launched.add(path),
        );
        final n = c.read(updateControllerProvider.notifier);
        await n.checkNow();
        await n.download();
        final s = c.read(updateControllerProvider);
        expect(s.phase, UpdatePhase.failed);
        expect(s.failure, UpdateFailure.checksumMismatch);
        expect(s.version.toString(), '0.3.0');
        expect(sink.discarded, isTrue);
        await n.install();
        expect(launched, isEmpty);
      },
    );

    test('download: an unexpected error counts as a network failure', () async {
      final c = _container(
        client: _github(<Uri>[]),
        sink: (_) => throw StateError('disk full'),
      );
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      await n.download();
      final s = c.read(updateControllerProvider);
      expect(s.phase, UpdatePhase.failed);
      expect(s.failure, UpdateFailure.network);
    });

    test('install: a launcher that throws is reported', () async {
      final c = _container(
        client: _github(<Uri>[]),
        launcher: (_, _) async => throw StateError('no permission'),
      );
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      await n.download();
      await n.install();
      final s = c.read(updateControllerProvider);
      expect(s.phase, UpdatePhase.failed);
      expect(s.failure, UpdateFailure.launchFailed);
      expect(s.version.toString(), '0.3.0');
    });

    test('a new check is possible after a failure', () async {
      var status = 503;
      final c = _container(client: _github(<Uri>[], apiStatus: () => status));
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.failed);
      status = 200;
      await n.checkNow();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.available);
    });
  });

  group('calls out of order do nothing', () {
    test('download and skip without an offer', () async {
      final calls = <Uri>[];
      final c = _container(client: _github(calls));
      final n = c.read(updateControllerProvider.notifier);
      await n.download();
      n.skip();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.idle);
      expect(calls, isEmpty);
    });

    test('a second check while one runs is ignored', () async {
      final calls = <Uri>[];
      final c = _container(client: _github(calls));
      final n = c.read(updateControllerProvider.notifier);
      await Future.wait(<Future<void>>[n.checkNow(), n.checkNow()]);
      expect(calls.where((u) => u.host == 'api.github.com'), hasLength(1));
    });

    test('no check once the download is ready', () async {
      final calls = <Uri>[];
      final c = _container(client: _github(calls));
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      await n.download();
      final before = calls.length;
      await n.checkNow();
      expect(calls, hasLength(before));
      expect(c.read(updateControllerProvider).phase, UpdatePhase.ready);
    });

    test('no second download of the same offer while busy', () async {
      final calls = <Uri>[];
      final c = _container(client: _github(calls));
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      await Future.wait(<Future<void>>[n.download(), n.download()]);
      expect(
        calls.where((u) => u.path.endsWith('SHA256SUMS.txt')),
        hasLength(1),
      );
    });
  });

  group('channel', () {
    test('config default applies while the settings are empty', () {
      final c = _container(
        client: _github(<Uri>[]),
        config: const AppConfig(
          appVersion: '0.2.0',
          updaterEnabled: true,
          updaterChannel: 'rc',
        ),
      );
      final n = c.read(updateControllerProvider.notifier);
      expect(n.channel, UpdateChannel.rc);
      expect(n.stage, ReleaseStage.rc);
    });

    test('auto follows the stage of the running version', () {
      final c = _container(
        client: _github(<Uri>[]),
        config: const AppConfig(
          appVersion: '0.2.0-beta.1',
          updaterEnabled: true,
        ),
      );
      expect(
        c.read(updateControllerProvider.notifier).stage,
        ReleaseStage.beta,
      );
    });

    test('development build has no stage', () {
      final c = _container(
        client: _github(<Uri>[]),
        config: const AppConfig(updaterEnabled: true),
      );
      expect(c.read(updateControllerProvider.notifier).stage, isNull);
    });
  });
}
