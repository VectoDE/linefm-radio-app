import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

import 'update_signing_fixture.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download';

SemVer v(String s) => SemVer.tryParse(s)!;

class MemorySink implements DownloadSink {
  final List<int> bytes = <int>[];
  bool closed = false;
  bool discarded = false;

  @override
  void add(List<int> chunk) => bytes.addAll(chunk);

  @override
  Future<String> close() async {
    closed = true;
    return 'memory';
  }

  @override
  Future<void> discard() async {
    discarded = true;
    bytes.clear();
  }
}

Map<String, Object?> _release(
  String version, {
  int? installerSize,
  String host = 'github.com',
  bool draft = false,
  bool signed = true,
}) => <String, Object?>{
  'tag_name': 'v$version',
  'draft': draft,
  'html_url':
      'https://github.com/VectoDE/linefm-radio-app/releases/tag/v$version',
  'assets': <Object?>[
    <String, Object?>{
      'name': 'linefm-radio-$version-windows-x64-setup.exe',
      'browser_download_url':
          'https://$host/VectoDE/linefm-radio-app/releases/download/v$version/'
          'linefm-radio-$version-windows-x64-setup.exe',
      'size': installerSize ?? _installer.length,
    },
    <String, Object?>{
      'name': 'SHA256SUMS.txt',
      'browser_download_url': '$_dl/v$version/SHA256SUMS.txt',
      'size': 200,
    },
    if (signed)
      <String, Object?>{
        'name': 'SHA256SUMS.txt.sig',
        'browser_download_url': '$_dl/v$version/SHA256SUMS.txt.sig',
        'size': 64,
      },
  ],
};

final List<int> _installer = utf8.encode('installer payload ' * 50);

/// Fake GitHub: the API listing, release files under github.com that
/// redirect once to the download host, and the files there.
MockClient _github({
  required List<Map<String, Object?>> releases,
  List<int>? installerBody,
  String? sums,
  String? signedSums,
  List<int>? signature,
  String redirectHost = 'release-assets.githubusercontent.com',
  String redirectScheme = 'https',
  List<Uri>? seen,
}) => MockClient((request) async {
  seen?.add(request.url);
  final url = request.url;
  if (url.host == 'api.github.com') {
    return http.Response(jsonEncode(releases), 200);
  }
  if (url.host == 'github.com') {
    final name = url.pathSegments.last;
    return http.Response(
      '',
      302,
      headers: <String, String>{
        'location': '$redirectScheme://$redirectHost/blob/$name',
      },
    );
  }
  if (url.host == redirectHost) {
    final name = url.pathSegments.last;
    final text =
        sums ??
        '${sha256.convert(_installer)}  '
            'linefm-radio-0.3.0-windows-x64-setup.exe\n';
    if (name == 'SHA256SUMS.txt') return http.Response(text, 200);
    if (name == 'SHA256SUMS.txt.sig') {
      return http.Response.bytes(
        signature ?? await signWithTestKey(utf8.encode(signedSums ?? text)),
        200,
      );
    }
    return http.Response.bytes(installerBody ?? _installer, 200);
  }
  return http.Response('not found', 404);
});

UpdateService _service(http.Client client, {Uri? api, List<int>? key}) =>
    UpdateService(client, api: api, publicKey: key ?? testUpdatePublicKey);

Future<UpdateCandidate?> _check(
  UpdateService s, {
  String running = '0.2.0',
  UpdateChannel channel = UpdateChannel.auto,
}) => s.check(
  running: v(running),
  channel: channel,
  target: DesktopTarget.windows,
);

void main() {
  group('channel filter', () {
    final releases = <Map<String, Object?>>[
      _release('1.0.0-rc.1'),
      _release('1.0.0-beta.2'),
      _release('0.3.0'),
      _release('0.9.0', draft: true),
      _release('0.1.0-alpha.1'),
    ];

    test('stable channel gets only stable releases', () async {
      final s = _service(_github(releases: releases));
      expect(
        (await _check(s, channel: UpdateChannel.stable))!.version,
        v('0.3.0'),
      );
    });

    test('beta channel takes the newest beta, rc or stable', () async {
      final s = _service(_github(releases: releases));
      final c = await _check(s, channel: UpdateChannel.beta);
      expect(c!.version, v('1.0.0-rc.1'));
    });

    test('rc installation defaults to rc and stable', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[
            _release('1.0.0-beta.3'),
            _release('1.0.0-rc.1'),
          ],
        ),
      );
      expect(await _check(s, running: '1.0.0-rc.1'), isNull);
      expect(UpdateChannel.auto.resolve(v('1.0.0-rc.1')), ReleaseStage.rc);
    });

    test('drafts and older versions are ignored', () async {
      final s = _service(_github(releases: releases));
      expect(
        await _check(s, running: '0.3.0', channel: UpdateChannel.stable),
        isNull,
      );
    });

    test('UpdateChannel.parse falls back to auto', () {
      expect(UpdateChannel.parse('BETA'), UpdateChannel.beta);
      expect(UpdateChannel.parse('nightly'), UpdateChannel.auto);
      expect(UpdateChannel.parse(null), UpdateChannel.auto);
    });
  });

  group('download', () {
    test('verified installer is written and closed', () async {
      final seen = <Uri>[];
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[_release('0.3.0')],
          seen: seen,
        ),
      );
      final sink = MemorySink();
      final path = await s.download((await _check(s))!, sink);
      expect(path, 'memory');
      expect(sink.bytes, _installer);
      expect(sink.closed, isTrue);
      expect(seen.map((u) => u.host).toSet(), <String>{
        'api.github.com',
        'github.com',
        'release-assets.githubusercontent.com',
      });
    });

    test('wrong checksum: rejected and discarded', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[_release('0.3.0')],
          installerBody: <int>[..._installer.take(_installer.length - 1), 0],
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await _check(s))!, sink),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.checksumMismatch,
          ),
        ),
      );
      expect(sink.discarded, isTrue);
      expect(sink.closed, isFalse);
    });

    test('no hash for the installer: rejected', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[_release('0.3.0')],
          sums: '${'0' * 64}  other-file.zip\n',
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await _check(s))!, sink),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.checksumMissing,
          ),
        ),
      );
      expect(sink.discarded, isTrue);
    });

    Future<void> expectSignatureRejected(
      UpdateService s, {
      bool checkFails = false,
    }) async {
      if (checkFails) {
        await expectLater(
          _check(s),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.failure,
              'failure',
              UpdateFailure.signatureInvalid,
            ),
          ),
        );
        return;
      }
      final sink = MemorySink();
      await expectLater(
        s.download((await _check(s))!, sink),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.signatureInvalid,
          ),
        ),
      );
      expect(sink.discarded, isTrue);
      expect(sink.closed, isFalse);
      expect(sink.bytes, isEmpty);
    }

    test('signature by another key: rejected and discarded', () async {
      await expectSignatureRejected(
        _service(
          _github(releases: <Map<String, Object?>>[_release('0.3.0')]),
          key: otherUpdatePublicKey,
        ),
      );
    });

    test('malformed pinned key: rejected and discarded', () async {
      await expectSignatureRejected(
        _service(
          _github(releases: <Map<String, Object?>>[_release('0.3.0')]),
          key: const <int>[1, 2, 3],
        ),
      );
    });

    test('tampered checksum file: signature fails, discarded', () async {
      final good =
          '${sha256.convert(_installer)}  '
          'linefm-radio-0.3.0-windows-x64-setup.exe\n';
      await expectSignatureRejected(
        _service(
          _github(
            releases: <Map<String, Object?>>[_release('0.3.0')],
            sums: '$good${'0' * 64}  extra.exe\n',
            signedSums: good,
          ),
        ),
      );
    });

    test('truncated signature: rejected and discarded', () async {
      await expectSignatureRejected(
        _service(
          _github(
            releases: <Map<String, Object?>>[_release('0.3.0')],
            signature: List<int>.filled(63, 1),
          ),
        ),
      );
    });

    test('release without signature file: refused at check', () async {
      await expectSignatureRejected(
        _service(
          _github(
            releases: <Map<String, Object?>>[_release('0.3.0', signed: false)],
          ),
        ),
        checkFails: true,
      );
    });

    test('redirect to a foreign host: rejected', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[_release('0.3.0')],
          redirectHost: 'evil.example',
        ),
      );
      await expectLater(
        s.download((await _check(s))!, MemorySink()),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.wrongHost,
          ),
        ),
      );
    });

    test('redirect to plain http: rejected', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[_release('0.3.0')],
          redirectScheme: 'http',
        ),
      );
      await expectLater(
        s.download((await _check(s))!, MemorySink()),
        throwsA(isA<UpdateException>()),
      );
    });

    test('asset URL on a foreign host is dropped: no installer', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[
            _release('0.3.0', host: 'evil.example'),
          ],
        ),
      );
      await expectLater(
        _check(s),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.noAsset,
          ),
        ),
      );
    });

    test('more bytes than announced: stopped at the cap', () async {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[
            _release('0.3.0', installerSize: _installer.length - 10),
          ],
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await _check(s))!, sink),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.tooLarge,
          ),
        ),
      );
      expect(sink.discarded, isTrue);
    });

    test('announced size above the hard cap: refused before download', () {
      final s = _service(
        _github(
          releases: <Map<String, Object?>>[
            _release('0.3.0', installerSize: maxInstallerBytes + 1),
          ],
        ),
      );
      expect(
        _check(s),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.tooLarge,
          ),
        ),
      );
    });

    test('API address other than the fixed one: refused', () {
      final s = _service(
        _github(releases: const <Map<String, Object?>>[]),
        api: Uri.parse('https://api.github.com/repos/someone/else/releases'),
      );
      expect(
        s.fetchReleases(),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.failure,
            'failure',
            UpdateFailure.wrongHost,
          ),
        ),
      );
    });
  });

  group('policy', () {
    test('download and redirect addresses', () {
      expect(isAllowedDownloadUri(Uri.parse('$_dl/v1.0.0/a.exe')), isTrue);
      expect(
        isAllowedDownloadUri(
          Uri.parse('https://github.com/other/repo/releases/download/v1/a'),
        ),
        isFalse,
      );
      expect(
        isAllowedDownloadUri(
          Uri.parse('http://github.com${_dl.substring(18)}'),
        ),
        isFalse,
      );
      expect(
        isAllowedDownloadUri(Uri.parse('https://github.com:8443/x')),
        isFalse,
      );
      expect(
        isAllowedRedirectUri(
          Uri.parse('https://objects.githubusercontent.com/x'),
        ),
        isTrue,
      );
      expect(
        isAllowedRedirectUri(Uri.parse('https://githubusercontent.com.evil/x')),
        isFalse,
      );
    });

    test('parseChecksums reads sha256sum output and drops conflicts', () {
      final a = 'a' * 64;
      final b = 'b' * 64;
      final sums = parseChecksums(
        '$a  one.exe\n$b *two.dmg\nnoise\n$a  dup\n$b  dup\n',
      );
      expect(sums, <String, String>{'one.exe': a, 'two.dmg': b});
    });

    test('pinned release key is a raw 32-byte Ed25519 key', () {
      expect(base64Decode(updateSigningPublicKeyBase64), hasLength(32));
      expect(signatureFileName, '$checksumFileName.sig');
    });

    test('asset names per operating system', () {
      expect(
        DesktopTarget.linux.assetNameFor(v('0.3.0')),
        'linefm-radio-0.3.0-linux-x64-setup.AppImage',
      );
      expect(
        DesktopTarget.macos.assetNameFor(v('1.0.0-rc.1')),
        'linefm-radio-1.0.0-rc.1-macos-setup.dmg',
      );
    });
  });
}
