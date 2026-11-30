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
import 'package:linefm_radio/features/update/update_controller.dart';

import '../../core/update/update_signing_fixture.dart';
import '../../support/in_memory_prefs_store.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download/v0.3.0';
const String _name = 'linefm-radio-0.3.0-windows-x64-setup.exe';
final List<int> _payload = utf8.encode('setup');

class _Sink implements DownloadSink {
  @override
  void add(List<int> chunk) {}
  @override
  Future<String> close() async => 'C:/tmp/$_name';
  @override
  Future<void> discard() async {}
}

MockClient _client(List<Uri> calls) => MockClient((r) async {
  calls.add(r.url);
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
  final sumsText = '${sha256.convert(_payload)}  $_name\n';
  if (r.url.path.endsWith('SHA256SUMS.txt.sig')) {
    return http.Response.bytes(
      await signWithTestKey(utf8.encode(sumsText)),
      200,
    );
  }
  if (r.url.path.endsWith('SHA256SUMS.txt')) {
    return http.Response(sumsText, 200);
  }
  return http.Response.bytes(_payload, 200);
});

ProviderContainer _container({
  required bool enabled,
  required List<Uri> calls,
  List<String>? launched,
  String version = '0.2.0',
}) {
  final c = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(InMemoryPrefsStore()),
      appConfigProvider.overrideWithValue(
        AppConfig(appVersion: version, updaterEnabled: enabled),
      ),
      updateTargetProvider.overrideWithValue(DesktopTarget.windows),
      updateServiceProvider.overrideWithValue(
        UpdateService(
          _client(calls),
          publicKeys: <List<int>>[testUpdatePublicKey],
        ),
      ),
      updateSinkFactoryProvider.overrideWithValue((_) => _Sink()),
      updateLauncherProvider.overrideWithValue(
        (path, target) async => launched?.add(path),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('disabled by config: inactive, no request', () async {
    final calls = <Uri>[];
    final c = _container(enabled: false, calls: calls);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
    await c.read(updateControllerProvider.notifier).checkNow();
    expect(calls, isEmpty);
  });

  test('development build (no version): inactive', () {
    final c = _container(enabled: true, calls: <Uri>[], version: '');
    expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
  });

  test('compile-time flag defaults to off', () {
    expect(const AppConfig().updaterEnabled, isFalse);
    expect(AppConfig.fromEnvironment().updaterEnabled, isFalse);
  });

  test('no service (main() skips it when the flag is off): inactive', () {
    final c = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(InMemoryPrefsStore()),
        appConfigProvider.overrideWithValue(
          const AppConfig(appVersion: '0.2.0', updaterEnabled: true),
        ),
        updateTargetProvider.overrideWithValue(DesktopTarget.windows),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
  });

  test('check only offers; download and install need the user', () async {
    final calls = <Uri>[];
    final launched = <String>[];
    final c = _container(enabled: true, calls: calls, launched: launched);
    final n = c.read(updateControllerProvider.notifier);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.idle);
    await n.checkNow();
    var s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.available);
    expect(s.version.toString(), '0.3.0');
    expect(calls.map((u) => u.host), <String>['api.github.com']);
    await n.install();
    expect(launched, isEmpty);
    await n.download();
    s = c.read(updateControllerProvider);
    expect(s.phase, UpdatePhase.ready);
    expect(launched, isEmpty);
    await n.install();
    expect(launched, <String>['C:/tmp/$_name']);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.installing);
  });

  test(
    'skipped version: background check stays quiet, manual shows it',
    () async {
      final calls = <Uri>[];
      final c = _container(enabled: true, calls: calls);
      final n = c.read(updateControllerProvider.notifier);
      await n.checkNow();
      n.skip();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.upToDate);
      expect(c.read(settingsProvider).skippedUpdateVersion, '0.3.0');
      await n.checkNow(manual: false);
      expect(c.read(updateControllerProvider).phase, UpdatePhase.upToDate);
      await n.checkNow();
      expect(c.read(updateControllerProvider).phase, UpdatePhase.available);
      expect(calls.where((u) => u.host != 'api.github.com'), isEmpty);
    },
  );

  test('channel from the settings wins over the config default', () {
    final c = _container(enabled: true, calls: <Uri>[]);
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(updateChannel: 'beta'));
    expect(
      c.read(updateControllerProvider.notifier).channel,
      UpdateChannel.beta,
    );
  });
}
