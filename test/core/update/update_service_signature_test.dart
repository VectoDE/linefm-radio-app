import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/update_service.dart';

import 'update_github_fake.dart';
import 'update_signing_fixture.dart';

/// The updater trusts SHA256SUMS.txt only with a valid Ed25519 signature.
void main() {
  group('signature', () {
    test('valid signature: installer verified and kept', () async {
      final s = fakeService(
        fakeGithub(releases: <Map<String, Object?>>[fakeRelease('0.3.0')]),
      );
      final sink = MemorySink();
      expect(await s.download((await checkUpdate(s))!, sink), 'memory');
      expect(sink.bytes, fakeInstaller);
      expect(sink.discarded, isFalse);
    });

    Future<void> expectSignatureRejected(
      UpdateService s, {
      bool checkFails = false,
    }) async {
      if (checkFails) {
        await expectLater(
          checkUpdate(s),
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
        s.download((await checkUpdate(s))!, sink),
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

    test('rotation: a signature by any pinned key is accepted', () async {
      final s = UpdateService(
        fakeGithub(releases: <Map<String, Object?>>[fakeRelease('0.3.0')]),
        publicKeys: <List<int>>[otherUpdatePublicKey, testUpdatePublicKey],
      );
      final sink = MemorySink();
      expect(await s.download((await checkUpdate(s))!, sink), 'memory');
      expect(sink.discarded, isFalse);
    });

    test('signature by another key: rejected and discarded', () async {
      await expectSignatureRejected(
        fakeService(
          fakeGithub(releases: <Map<String, Object?>>[fakeRelease('0.3.0')]),
          key: otherUpdatePublicKey,
        ),
      );
    });

    test('malformed pinned key: rejected and discarded', () async {
      await expectSignatureRejected(
        fakeService(
          fakeGithub(releases: <Map<String, Object?>>[fakeRelease('0.3.0')]),
          key: const <int>[1, 2, 3],
        ),
      );
    });

    test('tampered checksum file: signature fails, discarded', () async {
      final good =
          '${sha256.convert(fakeInstaller)}  '
          'linefm-radio-0.3.0-windows-x64-setup.exe\n';
      await expectSignatureRejected(
        fakeService(
          fakeGithub(
            releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
            sums: '$good${'0' * 64}  extra.exe\n',
            signedSums: good,
          ),
        ),
      );
    });

    test('truncated signature: rejected and discarded', () async {
      await expectSignatureRejected(
        fakeService(
          fakeGithub(
            releases: <Map<String, Object?>>[fakeRelease('0.3.0')],
            signature: List<int>.filled(63, 1),
          ),
        ),
      );
    });

    test('release without signature file: refused at check', () async {
      await expectSignatureRejected(
        fakeService(
          fakeGithub(
            releases: <Map<String, Object?>>[
              fakeRelease('0.3.0', signed: false),
            ],
          ),
        ),
        checkFails: true,
      );
    });
  });
}
