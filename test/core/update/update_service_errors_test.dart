import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

import 'update_signing_fixture.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download/v0.3.0';
const String _name = 'linefm-radio-0.3.0-windows-x64-setup.exe';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._answer);
  final Future<http.StreamedResponse> Function(http.BaseRequest) _answer;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _answer(request);
}

http.StreamedResponse _ok(Stream<List<int>> body, {int? length}) =>
    http.StreamedResponse(body, 200, contentLength: length);

http.StreamedResponse _bytes(List<int> data) =>
    _ok(Stream<List<int>>.value(data), length: data.length);

UpdateCandidate _candidate({
  int size = 5,
  String sumsUrl = '$_dl/SHA256SUMS.txt',
}) => UpdateCandidate(
  release: const GithubRelease(tag: 'v0.3.0', draft: false, assets: []),
  version: SemVer.tryParse('0.3.0')!,
  installer: ReleaseAsset(
    name: _name,
    url: Uri.parse('$_dl/$_name'),
    size: size,
  ),
  checksums: ReleaseAsset(
    name: 'SHA256SUMS.txt',
    url: Uri.parse(sumsUrl),
    size: 100,
  ),
  signature: ReleaseAsset(
    name: 'SHA256SUMS.txt.sig',
    url: Uri.parse('$_dl/SHA256SUMS.txt.sig'),
    size: 64,
  ),
);

class _Sink implements DownloadSink {
  bool discarded = false;
  @override
  void add(List<int> chunk) {}
  @override
  Future<String> close() async => 'x';
  @override
  Future<void> discard() async => discarded = true;
}

Future<void> _expectFailure(Future<Object?> run, UpdateFailure failure) =>
    expectLater(
      run,
      throwsA(
        isA<UpdateException>().having((e) => e.failure, 'failure', failure),
      ),
    );

void main() {
  test('UpdateException names the failure and the detail', () {
    expect(
      const UpdateException(UpdateFailure.tooLarge, '99').toString(),
      'UpdateException(tooLarge: 99)',
    );
  });

  group('release listing', () {
    test('invalid JSON is a bad response', () async {
      final s = UpdateService(
        _FakeClient((_) async => _bytes(utf8.encode('{not json'))),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.badResponse);
    });

    test('a JSON object instead of a list is a bad response', () async {
      final s = UpdateService(
        _FakeClient((_) async => _bytes(utf8.encode('{"a":1}'))),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.badResponse);
    });

    test('a connection error is a network failure', () async {
      final s = UpdateService(
        _FakeClient((_) async => throw http.ClientException('offline')),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.network);
    });

    test('no answer within the timeout is a network failure', () async {
      final s = UpdateService(
        _FakeClient((_) => Completer<http.StreamedResponse>().future),
        timeout: const Duration(milliseconds: 20),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.network);
    });

    test('a body that stalls is a network failure', () async {
      final s = UpdateService(
        _FakeClient((_) async => _ok(StreamController<List<int>>().stream)),
        timeout: const Duration(milliseconds: 20),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.network);
    });

    test('a body that breaks off is a network failure', () async {
      final s = UpdateService(
        _FakeClient(
          (_) async =>
              _ok(Stream<List<int>>.error(http.ClientException('reset'))),
        ),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.network);
    });

    test('an announced size above the cap is refused', () async {
      final s = UpdateService(
        _FakeClient(
          (_) async => _ok(
            Stream<List<int>>.value(<int>[1]),
            length: maxApiResponseBytes + 1,
          ),
        ),
      );
      await _expectFailure(s.fetchReleases(), UpdateFailure.tooLarge);
    });
  });

  group('download', () {
    test('a checksum file that is not text is a bad response', () async {
      final sink = _Sink();
      const sums = <int>[0xff, 0xfe, 0xfd];
      final signature = await signWithTestKey(sums);
      final s = UpdateService(
        _FakeClient(
          (r) async => _bytes(r.url.path.endsWith('.sig') ? signature : sums),
        ),
        publicKeys: <List<int>>[testUpdatePublicKey],
      );
      await _expectFailure(
        s.download(_candidate(), sink),
        UpdateFailure.badResponse,
      );
      expect(sink.discarded, isTrue);
    });

    test('a checksum file outside the repository is refused', () async {
      var requests = 0;
      final s = UpdateService(
        _FakeClient((_) async {
          requests++;
          return _bytes(<int>[]);
        }),
      );
      await _expectFailure(
        s.download(
          _candidate(sumsUrl: 'https://evil.example/SHA256SUMS.txt'),
          _Sink(),
        ),
        UpdateFailure.wrongHost,
      );
      expect(requests, 0, reason: 'no request leaves for a foreign host');
    });

    test('fewer bytes than announced is a bad response', () async {
      final sink = _Sink();
      final sums = utf8.encode('${'a' * 64}  $_name\n');
      final signature = await signWithTestKey(sums);
      final s = UpdateService(
        _FakeClient((r) async {
          if (r.url.path.endsWith('SHA256SUMS.txt')) return _bytes(sums);
          if (r.url.path.endsWith('.sig')) return _bytes(signature);
          return _bytes(<int>[1, 2]);
        }),
        publicKeys: <List<int>>[testUpdatePublicKey],
      );
      await _expectFailure(
        s.download(_candidate(), sink),
        UpdateFailure.badResponse,
      );
      expect(sink.discarded, isTrue);
    });

    test('a redirect without a location is refused', () async {
      final s = UpdateService(
        _FakeClient(
          (_) async =>
              http.StreamedResponse(const Stream<List<int>>.empty(), 302),
        ),
      );
      await _expectFailure(
        s.download(_candidate(), _Sink()),
        UpdateFailure.wrongHost,
      );
    });
  });

  group('versions', () {
    SemVer v(String s) => SemVer.tryParse(s)!;

    test('pre-release identifiers: numbers before names, then by length', () {
      expect(v('1.0.0-rc.1') < v('1.0.0-rc.x'), isTrue);
      expect(v('1.0.0-rc.x') > v('1.0.0-rc.1'), isTrue);
      expect(v('1.0.0-rc.a') < v('1.0.0-rc.b'), isTrue);
      expect(v('1.0.0-rc') < v('1.0.0-rc.1'), isTrue);
      expect(v('1.0.0-rc.2') > v('1.0.0-rc.1'), isTrue);
      expect(v('1.0.0') > v('1.0.0-rc.1'), isTrue);
    });

    test('equal versions are equal and hash alike', () {
      expect(v('1.2.3-beta.4'), v('1.2.3-beta.4'));
      expect(v('1.2.3-beta.4').hashCode, v('1.2.3-beta.4').hashCode);
      expect(v('1.2.3') == v('1.2.4'), isFalse);
    });
  });

  test('every channel names the lowest stage it accepts', () {
    final running = SemVer.tryParse('1.0.0')!;
    expect(UpdateChannel.stable.resolve(running), ReleaseStage.stable);
    expect(UpdateChannel.rc.resolve(running), ReleaseStage.rc);
    expect(UpdateChannel.beta.resolve(running), ReleaseStage.beta);
    expect(UpdateChannel.alpha.resolve(running), ReleaseStage.alpha);
  });
}
