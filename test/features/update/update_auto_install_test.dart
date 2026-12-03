import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/domain/app_settings.dart';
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

/// How the fake release answers for the signature file.
enum _Sig { valid, tampered, missing, wrongKey }

/// GitHub fake with one release v0.3.0; [sig] decides what the signature
/// of SHA256SUMS.txt looks like.
MockClient _github({_Sig sig = _Sig.valid}) => MockClient((r) async {
  if (r.url.host == 'api.github.com') {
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
            if (sig != _Sig.missing)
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
  final sums = '${sha256.convert(_payload)}  $_name\n';
  if (r.url.path.endsWith('SHA256SUMS.txt.sig')) {
    final signed = await signWithTestKey(
      utf8.encode(sig == _Sig.tampered ? '$sums# changed\n' : sums),
    );
    return http.Response.bytes(signed, 200);
  }
  if (r.url.path.endsWith('SHA256SUMS.txt')) return http.Response(sums, 200);
  return http.Response.bytes(_payload, 200);
});

Future<ProviderContainer> _container({
  _Sig sig = _Sig.valid,
  bool autoInstall = true,
  AppConfig config = const AppConfig(appVersion: '0.2.0', updaterEnabled: true),
  DesktopTarget? target = DesktopTarget.windows,
  bool withService = true,
  List<String>? launched,
  _Sink? sink,
}) async {
  final prefs = InMemoryPrefsStore();
  if (!autoInstall) {
    await prefs.writeSettings(const AppSettings(autoInstallUpdates: false));
  }
  final key = sig == _Sig.wrongKey ? otherUpdatePublicKey : testUpdatePublicKey;
  final c = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      appConfigProvider.overrideWithValue(config),
      updateTargetProvider.overrideWithValue(target),
      updateServiceProvider.overrideWithValue(
        withService
            ? UpdateService(_github(sig: sig), publicKeys: <List<int>>[key])
            : null,
      ),
      updateSinkFactoryProvider.overrideWithValue((_) => sink ?? _Sink()),
      updateAutoInstallDelayProvider.overrideWithValue(_notice),
      updateLauncherProvider.overrideWithValue(
        (path, _) async => launched?.add(path),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Short real notice for the tests; they run with real timers.
const Duration _notice = Duration(milliseconds: 40);

Future<void> _backgroundCheck(ProviderContainer c) =>
    c.read(updateControllerProvider.notifier).checkNow(manual: false);

Future<void> _wait([Duration d = _notice]) => Future<void>.delayed(d * 3);

void main() {
  test('automatic installs are on by default', () {
    expect(const AppSettings().autoInstallUpdates, isTrue);
    expect(
      AppSettings.fromJson(<String, Object?>{}).autoInstallUpdates,
      isTrue,
    );
    expect(
      AppSettings.fromJson(<String, Object?>{'autoInstallUpdates': false})
          .autoInstallUpdates,
      isFalse,
    );
  });

  test('background find: verified download, notice, then install', () async {
    final launched = <String>[];
    final c = await _container(launched: launched);
    await _backgroundCheck(c);
    final s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.ready);
    expect(s.automatic, isTrue, reason: 'install is pending');
    expect(launched, isEmpty, reason: 'nothing starts before the notice');

    await Future<void>.delayed(_notice ~/ 2);
    expect(launched, isEmpty);
    await _wait();
    expect(launched, <String>['C:/tmp/$_name']);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.installing);
  });

  test('"Not now" keeps the download and installs nothing', () async {
    final launched = <String>[];
    final c = await _container(launched: launched);
    await _backgroundCheck(c);
    c.read(updateControllerProvider.notifier).cancelAutoInstall();
    await _wait();
    final s = c.read(updateControllerProvider);
    expect(launched, isEmpty);
    expect(s.phase, UpdatePhase.ready);
    expect(s.automatic, isFalse);
    expect(s.path, 'C:/tmp/$_name');
  });

  test('switching it off during the notice stops the install', () async {
    final launched = <String>[];
    final c = await _container(launched: launched);
    await _backgroundCheck(c);
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(autoInstallUpdates: false));
    await _wait();
    expect(launched, isEmpty);
  });

  test('switch off: the background find waits for "Download"', () async {
    final launched = <String>[];
    final c = await _container(autoInstall: false, launched: launched);
    await _backgroundCheck(c);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.available);
    await _wait();
    expect(launched, isEmpty);
  });

  test('"Check now" never installs on its own', () async {
    final launched = <String>[];
    final c = await _container(launched: launched);
    await c.read(updateControllerProvider.notifier).checkNow();
    expect(c.read(updateControllerProvider).phase, UpdatePhase.available);
    await _wait();
    expect(launched, isEmpty);
  });

  group('fails closed: no install without a valid signature', () {
    for (final (sig, label) in <(_Sig, String)>[
      (_Sig.tampered, 'checksum file changed after signing'),
      (_Sig.missing, 'signature file missing'),
      (_Sig.wrongKey, 'signed with a key the app does not pin'),
    ]) {
      test(label, () async {
        final launched = <String>[];
        final sink = _Sink();
        final c = await _container(sig: sig, launched: launched, sink: sink);
        await _backgroundCheck(c);
        await _wait();
        final s = c.read(updateControllerProvider);
        expect(s.phase, UpdatePhase.failed);
        expect(s.failure, UpdateFailure.signatureInvalid);
        expect(launched, isEmpty);
        if (sig != _Sig.missing) expect(sink.discarded, isTrue);
      });
    }
  });

  group('store and other builds without the updater never install', () {
    test('updater not compiled in (store build)', () async {
      final launched = <String>[];
      final c = await _container(
        config: const AppConfig(appVersion: '0.2.0'),
        launched: launched,
      );
      expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
      await _backgroundCheck(c);
      await _wait();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
      expect(launched, isEmpty);
    });

    test('no installer target (mobile, web)', () async {
      final launched = <String>[];
      final c = await _container(target: null, launched: launched);
      await _backgroundCheck(c);
      expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
      expect(launched, isEmpty);
    });

    test('no updater service', () async {
      final launched = <String>[];
      final c = await _container(withService: false, launched: launched);
      await _backgroundCheck(c);
      expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
      expect(launched, isEmpty);
    });
  });
}
