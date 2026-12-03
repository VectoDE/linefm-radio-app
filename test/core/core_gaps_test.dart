import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';
import 'package:linefm_radio/core/perf/perf_marks_io.dart' as io;
import 'package:linefm_radio/core/update/update_platform_io.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._answer);
  final Future<http.StreamedResponse> Function(http.BaseRequest) _answer;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _answer(request);
}

Future<void> _expectFailure(Future<Object?> run, UpdateFailure failure) =>
    expectLater(
      run,
      throwsA(
        isA<UpdateException>().having((e) => e.failure, 'failure', failure),
      ),
    );

/// RandomAccessFile whose close fails; everything else forwards.
class _BrokenRaf implements RandomAccessFile {
  _BrokenRaf(this.inner);

  final RandomAccessFile inner;

  @override
  void writeFromSync(List<int> buffer, [int start = 0, int? end]) =>
      inner.writeFromSync(buffer, start, end);

  @override
  Future<void> close() async {
    await inner.close();
    throw const FileSystemException('already closed');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// File that hands out a [_BrokenRaf] when opened.
class _BrokenFile implements File {
  _BrokenFile(this.inner);

  final File inner;

  @override
  String get path => inner.path;

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      _BrokenRaf(inner.openSync(mode: mode));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('perf marks', () {
    test('the switch is off in normal builds', () {
      expect(kPerfMarks, isFalse);
      perfMark('nothing');
    });

    test('an enabled mark is handed to the writer', () {
      final seen = <String>[];
      perfMark('first-frame', enabled: true, write: seen.add);
      perfMark('ignored', write: seen.add);
      expect(seen, <String>['first-frame']);
    });

    test('a file in the environment receives the mark', () async {
      final dir = await Directory.systemTemp.createTemp('linefm_perf');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}marks.tsv');
      io.writeMark(
        'first-frame',
        environment: <String, String>{'LINEFM_PERF_FILE': file.path},
      );
      final line = file.readAsStringSync().trim().split('\t');
      expect(line.first, 'first-frame');
      expect(int.parse(line.last), greaterThan(0));
    });

    test('an unwritable file never disturbs the app', () async {
      final dir = await Directory.systemTemp.createTemp('linefm_perf');
      addTearDown(() => dir.delete(recursive: true));
      io.writeMarkTo(dir.path, 'x');
    });

    test('Android without a file logs the mark', () {
      final seen = <String>[];
      io.writeMark(
        'main',
        environment: const <String, String>{},
        android: true,
        log: (name, micros) => seen.add('$name:${micros > 0}'),
      );
      expect(seen, <String>['main:true']);
    });

    test('other systems without a file do nothing', () {
      io.writeMark(
        'main',
        environment: const <String, String>{'LINEFM_PERF_FILE': ''},
        android: false,
        log: (_, _) => fail('must not log'),
      );
    });

    test('the log line has the documented shape', () {
      final lines = <String>[];
      runZoned(
        () => io.logMark('main', 42),
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      expect(lines, <String>['LINEFM_PERF main 42']);
    });

    test('the default log writes to the console without a file', () {
      final lines = <String>[];
      runZoned(
        () => io.writeMark(
          'main',
          environment: const <String, String>{},
          android: true,
        ),
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      expect(lines.single, startsWith('LINEFM_PERF main '));
    });

    test('the real environment is the default', () {
      // No LINEFM_PERF_FILE in a test run: nothing is written.
      io.writeMark('main', android: false);
    });
  });

  group('desktop update target', () {
    test('maps the operating system', () {
      expect(
        currentDesktopTarget(operatingSystem: 'windows'),
        DesktopTarget.windows,
      );
      expect(
        currentDesktopTarget(operatingSystem: 'macos'),
        DesktopTarget.macos,
      );
      expect(
        currentDesktopTarget(operatingSystem: 'linux'),
        DesktopTarget.linux,
      );
      expect(currentDesktopTarget(operatingSystem: 'android'), isNull);
      expect(currentDesktopTarget(operatingSystem: 'ios'), isNull);
    });

    test('the running system is the default', () {
      expect(
        currentDesktopTarget(),
        currentDesktopTarget(operatingSystem: Platform.operatingSystem),
      );
    });

    test('discard survives a file that cannot be closed again', () async {
      final sink = IOOverrides.runZoned(
        () => createDownloadSink('a.exe'),
        createFile: (path) => _BrokenFile(Zone.root.run(() => File(path))),
      );
      sink.add(<int>[1, 2, 3]);
      await sink.discard();
    });
  });

  group('release listing', () {
    test('assets of the wrong shape are dropped', () async {
      final body = jsonEncode(<Object?>[
        <String, Object?>{
          'tag_name': 'v0.3.0',
          'html_url': 'https://example.com/x',
          'assets': <Object?>[
            'not a map',
            <String, Object?>{
              'name': 5,
              'browser_download_url': 'https://github.com/x',
              'size': 1,
            },
            <String, Object?>{
              'name': 'a',
              'browser_download_url': 'https://evil.example/a',
              'size': 1,
            },
          ],
        },
      ]);
      final service = UpdateService(
        _FakeClient(
          (_) async => http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(body)),
            200,
          ),
        ),
      );
      final releases = await service.fetchReleases();
      expect(releases.single.assets, isEmpty);
      expect(releases.single.htmlUrl, isNull);
    });

    test('a body above the cap without an announced size is refused', () async {
      final service = UpdateService(
        _FakeClient(
          (_) async => http.StreamedResponse(
            Stream<List<int>>.value(
              List<int>.filled(maxApiResponseBytes + 1, 0),
            ),
            200,
          ),
        ),
      );
      await _expectFailure(service.fetchReleases(), UpdateFailure.tooLarge);
    });

    test(
      'a failing error body of a redirect, status or size is ignored',
      () async {
        Future<http.StreamedResponse> broken(int status, {int? length}) async =>
            http.StreamedResponse(
              Stream<List<int>>.error(http.ClientException('reset')),
              status,
              contentLength: length,
            );
        await _expectFailure(
          UpdateService(_FakeClient((_) => broken(302))).fetchReleases(),
          UpdateFailure.wrongHost,
        );
        await _expectFailure(
          UpdateService(_FakeClient((_) => broken(500))).fetchReleases(),
          UpdateFailure.network,
        );
        await _expectFailure(
          UpdateService(
            _FakeClient((_) => broken(200, length: maxApiResponseBytes + 1)),
          ).fetchReleases(),
          UpdateFailure.tooLarge,
        );
        await pumpEventQueue();
      },
    );
  });

  group('AppConfig', () {
    test('the version label falls back to the dev version', () {
      const dev = AppConfig();
      expect(dev.isDevBuild, isTrue);
      expect(dev.versionLabel, '0.0.0-dev');
      const release = AppConfig(appVersion: '1.2.3');
      expect(release.isDevBuild, isFalse);
      expect(release.versionLabel, '1.2.3');
    });

    test('copyWith replaces each value and keeps the others', () {
      const base = AppConfig();
      final changed = base.copyWith(
        appEnv: 'prod',
        appVersion: '1.2.3',
        appCommit: 'abc',
        webBaseUrl: 'https://x.example',
        umamiUrl: 'https://u.example',
        umamiWebsiteId: 'id',
        sentryDsn: 'dsn',
        sentryEnvironment: 'env',
        firebaseEnabled: true,
        wsEnabled: true,
        gscVerification: 'gsc',
        gtmId: 'GTM-ABCD',
        ga4MeasurementId: 'G-ABCD',
        trustGridinsoftUrl: 'https://g.example',
        trustTrustpilotUrl: 'https://t.example',
        trustpilotBusinessUnitId: 'b' * 24,
        trustpilotTemplateId: 'c' * 24,
        stationsUrl: 'https://s.example',
        showListenerCount: true,
        updaterEnabled: true,
        updaterChannel: 'rc',
        isWeb: true,
      );
      expect(changed.appEnv, 'prod');
      expect(changed.appVersion, '1.2.3');
      expect(changed.appCommit, 'abc');
      expect(changed.webBaseUrl, 'https://x.example');
      expect(changed.umamiUrl, 'https://u.example');
      expect(changed.umamiWebsiteId, 'id');
      expect(changed.sentryDsn, 'dsn');
      expect(changed.sentryEnvironment, 'env');
      expect(changed.firebaseEnabled, isTrue);
      expect(changed.wsEnabled, isTrue);
      expect(changed.gscVerification, 'gsc');
      expect(changed.gtmId, 'GTM-ABCD');
      expect(changed.ga4MeasurementId, 'G-ABCD');
      expect(changed.trustGridinsoftUrl, 'https://g.example');
      expect(changed.trustTrustpilotUrl, 'https://t.example');
      expect(changed.stationsUrl, 'https://s.example');
      expect(changed.showListenerCount, isTrue);
      expect(changed.updaterEnabled, isTrue);
      expect(changed.updaterChannel, 'rc');
      expect(changed.isWeb, isTrue);
      final same = changed.copyWith();
      expect(same.appEnv, 'prod');
      expect(same.updaterEnabled, isTrue);
      expect(same.updaterChannel, 'rc');
      expect(same.isWeb, isTrue);
    });

    test('the Trustpilot widget needs web, a profile and both IDs', () {
      final ids = 'a' * 24;
      final full = AppConfig(
        isWeb: true,
        trustTrustpilotUrl: 'https://t.example',
        trustpilotBusinessUnitId: ids,
        trustpilotTemplateId: ids,
      );
      expect(full.trustpilotWidgetConfigured, isTrue);
      expect(full.copyWith(isWeb: false).trustpilotWidgetConfigured, isFalse);
      expect(
        full.copyWith(trustTrustpilotUrl: '').trustpilotWidgetConfigured,
        isFalse,
      );
      expect(
        full.copyWith(trustpilotBusinessUnitId: 'x').trustpilotWidgetConfigured,
        isFalse,
      );
      expect(
        full.copyWith(trustpilotTemplateId: 'x').trustpilotWidgetConfigured,
        isFalse,
      );
    });

    test('Google reach measurement is web only and needs a valid ID', () {
      const web = AppConfig(isWeb: true, gtmId: 'GTM-ABCD');
      expect(web.googleAnalyticsConfigured, isTrue);
      expect(web.copyWith(isWeb: false).googleAnalyticsConfigured, isFalse);
      expect(web.copyWith(gtmId: 'bad').googleAnalyticsConfigured, isFalse);
    });

    test('Firebase platforms: web, Android, iOS, macOS', () {
      bool on(TargetPlatform p, {bool web = false}) =>
          AppConfig.firebaseSupportedOn(web: web, platform: p);
      expect(on(TargetPlatform.windows, web: true), isTrue);
      expect(on(TargetPlatform.android), isTrue);
      expect(on(TargetPlatform.iOS), isTrue);
      expect(on(TargetPlatform.macOS), isTrue);
      expect(on(TargetPlatform.windows), isFalse);
      expect(on(TargetPlatform.linux), isFalse);
      expect(
        AppConfig.firebasePlatformSupported,
        on(defaultTargetPlatform, web: kIsWeb),
      );
    });
  });
}
