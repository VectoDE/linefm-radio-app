import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

import 'update_github_fake.dart';

void main() {
  group('channel filter', () {
    final releases = <Map<String, Object?>>[
      fakeRelease('1.0.0-rc.1'),
      fakeRelease('1.0.0-beta.2'),
      fakeRelease('0.3.0'),
      fakeRelease('0.9.0', draft: true),
      fakeRelease('0.1.0-alpha.1'),
    ];

    test('stable channel gets only stable releases', () async {
      final s = fakeService(fakeGithub(releases: releases));
      expect(
        (await checkUpdate(s, channel: UpdateChannel.stable))!.version,
        v('0.3.0'),
      );
    });

    test('beta channel takes the newest beta, rc or stable', () async {
      final s = fakeService(fakeGithub(releases: releases));
      final c = await checkUpdate(s, channel: UpdateChannel.beta);
      expect(c!.version, v('1.0.0-rc.1'));
    });

    test('rc installation defaults to rc and stable', () async {
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[
            fakeRelease('1.0.0-beta.3'),
            fakeRelease('1.0.0-rc.1'),
          ],
        ),
      );
      expect(await checkUpdate(s, running: '1.0.0-rc.1'), isNull);
      expect(UpdateChannel.auto.resolve(v('1.0.0-rc.1')), ReleaseStage.rc);
    });

    test('drafts and older versions are ignored', () async {
      final s = fakeService(fakeGithub(releases: releases));
      expect(
        await checkUpdate(s, running: '0.3.0', channel: UpdateChannel.stable),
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
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
          seen: seen,
        ),
      );
      final sink = MemorySink();
      final path = await s.download((await checkUpdate(s))!, sink);
      expect(path, 'memory');
      expect(sink.bytes, fakeInstaller);
      expect(sink.closed, isTrue);
      expect(seen.map((u) => u.host).toSet(), <String>{
        'api.github.com',
        'github.com',
        'release-assets.githubusercontent.com',
      });
    });

    test('wrong checksum: rejected and discarded', () async {
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
          installerBody: <int>[
            ...fakeInstaller.take(fakeInstaller.length - 1),
            0,
          ],
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await checkUpdate(s))!, sink),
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
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
          sums: '${'0' * 64}  other-file.zip\n',
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await checkUpdate(s))!, sink),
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

    test('redirect to a foreign host: rejected', () async {
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
          redirectHost: 'evil.example',
        ),
      );
      await expectLater(
        s.download((await checkUpdate(s))!, MemorySink()),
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
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
          redirectScheme: 'http',
        ),
      );
      await expectLater(
        s.download((await checkUpdate(s))!, MemorySink()),
        throwsA(isA<UpdateException>()),
      );
    });

    test('asset URL on a foreign host is dropped: no installer', () async {
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[
            fakeRelease('0.3.0', host: 'evil.example'),
          ],
        ),
      );
      await expectLater(
        checkUpdate(s),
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
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[
            fakeRelease('0.3.0', installerSize: fakeInstaller.length - 10),
          ],
        ),
      );
      final sink = MemorySink();
      await expectLater(
        s.download((await checkUpdate(s))!, sink),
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
      final s = fakeService(
        fakeGithub(
          releases: <Map<String, Object?>>[
            fakeRelease('0.3.0', installerSize: maxInstallerBytes + 1),
          ],
        ),
      );
      expect(
        checkUpdate(s),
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
      final s = fakeService(
        fakeGithub(releases: const <Map<String, Object?>>[]),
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
      expect(isAllowedDownloadUri(Uri.parse('$fakeDl/v1.0.0/a.exe')), isTrue);
      expect(
        isAllowedDownloadUri(
          Uri.parse('https://github.com/other/repo/releases/download/v1/a'),
        ),
        isFalse,
      );
      expect(
        isAllowedDownloadUri(
          Uri.parse('http://github.com${fakeDl.substring(18)}'),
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
      expect(updateSigningPublicKeysBase64, isNotEmpty);
      for (final key in updateSigningPublicKeysBase64) {
        expect(base64Decode(key), hasLength(32));
      }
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
