import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/app_version.dart';

OpenItem item(List<String> labels) => OpenItem(labels.toSet());
SemVer v(String s) => SemVer.tryParse(s)!;

void main() {
  group('SemVer', () {
    test('liest Tags mit und ohne v, Vorabstufe und Build', () {
      expect(v('v0.1.0-alpha.3').toString(), '0.1.0-alpha.3');
      expect(v('1.2.3+7').toString(), '1.2.3');
      expect(SemVer.tryParse('1.0'), isNull);
      expect(SemVer.tryParse('01.0.0'), isNull);
    });

    test('Rangfolge nach SemVer 2.0.0', () {
      final ordered = <String>[
        '0.1.0-alpha.1',
        '0.1.0-alpha.2',
        '0.1.0-alpha.10',
        '0.1.0-beta.1',
        '0.1.0',
        '1.0.0-rc.1',
        '1.0.0-rc.2',
        '1.0.0',
        '1.0.1',
        '1.1.0',
      ].map(v).toList();
      for (var i = 0; i + 1 < ordered.length; i++) {
        expect(ordered[i] < ordered[i + 1], isTrue, reason: '${ordered[i]}');
      }
    });

    test('Stufe und Nummer', () {
      expect(v('0.1.0-beta.4').stage, ReleaseStage.beta);
      expect(v('0.1.0-beta.4').preNumber, 4);
      expect(v('1.0.0').stage, ReleaseStage.stable);
      expect(v('0.0.0-dev').stage, isNull);
    });
  });

  group('Stufe aus offenen Tickets', () {
    test('offenes Feature-Ticket -> alpha', () {
      expect(
        stageFromItems([
          item(['typ:feature']),
          item(['bug']),
        ]),
        ReleaseStage.alpha,
      );
    });

    test('alle Features zu, anderes offen -> beta', () {
      expect(
        stageFromItems([
          item(['bug']),
          item(['nur-noch:linefm-studios']),
        ]),
        ReleaseStage.beta,
      );
    });

    test('nur noch nur-noch:linefm-studios offen -> rc', () {
      expect(
        stageFromItems([
          item(['nur-noch:linefm-studios', 'typ:feature']),
          item(['nur-noch:linefm-studios']),
        ]),
        ReleaseStage.rc,
      );
    });

    test('nichts offen -> stabil', () {
      expect(stageFromItems(const []), ReleaseStage.stable);
    });
  });

  group('Letztes Release', () {
    test('höchster Tag nach SemVer, fremde Tags ignoriert', () {
      expect(
        latestRelease([
          'v0.1.0-alpha.9',
          'v0.1.0-alpha.10',
          'v0.0.0-dev.3',
          'irgendwas',
          '',
        ]).toString(),
        '0.1.0-alpha.10',
      );
      expect(latestRelease(const []), isNull);
    });
  });

  group('Milestones', () {
    test('reads 0.N, v0.N and 0.N.0 up to 0.9, ignores the rest', () {
      expect(
        milestoneMinors(['0.2', 'v0.3', '0.4.0', '0.10', '1.0', 'Launch']),
        {2, 3, 4},
      );
    });
  });

  group('Next version', () {
    test('first release is 0.1.0', () {
      expect(
        nextVersion(last: null, allowed: ReleaseStage.alpha).toString(),
        '0.1.0',
      );
      expect(firstVersion.toString(), '0.1.0');
      expect(firstVersion.isPublishedAsPreRelease, isTrue);
    });

    test('old alpha and beta tags lead to 0.1.0', () {
      for (final last in ['0.1.0-alpha.45', '0.1.0-beta.3']) {
        expect(
          nextVersion(last: v(last), allowed: ReleaseStage.alpha).toString(),
          '0.1.0',
        );
      }
    });

    test('a breaking change after 1.0 starts a beta of the next major', () {
      expect(
        nextVersion(
          last: v('v1.4.2'),
          allowed: ReleaseStage.stable,
          change: ChangeKind.major,
        ).toString(),
        '2.0.0-beta.1',
      );
      expect(
        nextVersion(
          last: v('v2.0.0-beta.1'),
          allowed: ReleaseStage.rc,
        ).toString(),
        '2.0.0-beta.2',
      );
      expect(
        nextVersion(
          last: v('v2.0.0-beta.2'),
          allowed: ReleaseStage.stable,
        ).toString(),
        '2.0.0',
      );
    });

    test('every further merge is a patch release in 0.x', () {
      expect(
        nextVersion(
          last: v('v0.1.0'),
          allowed: ReleaseStage.beta,
          change: ChangeKind.major,
        ).toString(),
        '0.1.1',
      );
      expect(
        nextVersion(last: v('0.1.7'), allowed: ReleaseStage.alpha).toString(),
        '0.1.8',
      );
    });

    test('a closed milestone above the current minor raises it', () {
      expect(
        nextVersion(
          last: v('0.1.4'),
          allowed: ReleaseStage.alpha,
          milestones: {1, 2, 3},
        ).toString(),
        '0.3.0',
      );
      expect(
        nextVersion(
          last: v('0.3.0'),
          allowed: ReleaseStage.alpha,
          milestones: {2, 3},
        ).toString(),
        '0.3.1',
      );
    });

    test('0.x stops at 0.9.x', () {
      expect(
        nextVersion(
          last: v('0.9.2'),
          allowed: ReleaseStage.alpha,
          milestones: {9, 10},
        ).toString(),
        '0.9.3',
      );
    });

    test('0.9.x -> 1.0.0-rc.N -> 1.0.0', () {
      expect(
        nextVersion(last: v('0.9.1'), allowed: ReleaseStage.rc).toString(),
        '1.0.0-rc.1',
      );
      expect(
        nextVersion(last: v('0.9.1'), allowed: ReleaseStage.stable).toString(),
        '1.0.0-rc.1',
      );
      expect(
        nextVersion(last: v('1.0.0-rc.1'), allowed: ReleaseStage.rc).toString(),
        '1.0.0-rc.2',
      );
      expect(
        nextVersion(
          last: v('1.0.0-rc.2'),
          allowed: ReleaseStage.stable,
        ).toString(),
        '1.0.0',
      );
    });

    test('owner-only open below 0.9 stays in 0.x', () {
      expect(
        nextVersion(last: v('0.4.2'), allowed: ReleaseStage.rc).toString(),
        '0.4.3',
      );
      expect(
        nextVersion(last: v('0.4.2'), allowed: ReleaseStage.stable).toString(),
        '0.4.3',
      );
      expect(
        nextVersion(
          last: v('0.4.2'),
          allowed: ReleaseStage.rc,
          milestones: {5},
        ).toString(),
        '0.5.0',
      );
    });

    test('note asks for milestones to reach 0.9 first', () {
      final last = v('0.4.2');
      final next = nextVersion(last: last, allowed: ReleaseStage.rc);
      expect(
        zeroNineNote(last: last, allowed: ReleaseStage.rc, next: next),
        contains('0.9'),
      );
      expect(
        zeroNineNote(last: last, allowed: ReleaseStage.alpha, next: next),
        isNull,
      );
      final l9 = v('0.9.1');
      expect(
        zeroNineNote(
          last: l9,
          allowed: ReleaseStage.rc,
          next: nextVersion(last: l9, allowed: ReleaseStage.rc),
        ),
        isNull,
      );
    });

    test('no step back when a ticket opens again', () {
      expect(
        nextVersion(
          last: v('1.0.0-rc.1'),
          allowed: ReleaseStage.alpha,
        ).toString(),
        '1.0.0-rc.2',
      );
    });

    test('from 1.0.0 after Conventional Commits', () {
      final last = v('1.0.0');
      expect(
        nextVersion(last: last, allowed: ReleaseStage.alpha).toString(),
        '1.0.1',
      );
      expect(
        nextVersion(
          last: last,
          allowed: ReleaseStage.stable,
          change: changeKindOf(['fix: x', 'feat(player): y']),
        ).toString(),
        '1.1.0',
      );
      expect(
        nextVersion(
          last: last,
          allowed: ReleaseStage.stable,
          change: changeKindOf(['feat!: new']),
        ).toString(),
        '2.0.0-beta.1',
      );
    });

    test('GitHub pre-release for 0.x and rc, not from 1.0.0', () {
      expect(v('0.3.1').isPublishedAsPreRelease, isTrue);
      expect(v('1.0.0-rc.1').isPublishedAsPreRelease, isTrue);
      expect(v('1.0.0').isPublishedAsPreRelease, isFalse);
    });
  });

  group('Kanalfilter', () {
    final releases = <ReleaseInfo>[
      const ReleaseInfo(tag: 'v0.1.0-alpha.5'),
      const ReleaseInfo(tag: 'v0.1.0-beta.1'),
      const ReleaseInfo(tag: 'v0.1.0-beta.2', draft: true),
      const ReleaseInfo(tag: 'v1.0.0-rc.1'),
      const ReleaseInfo(tag: 'kaputt'),
    ];

    test('Standardkanal ist die eigene Stufe', () {
      expect(defaultChannelFor(v('0.1.0-alpha.2')), ReleaseStage.alpha);
      expect(defaultChannelFor(v('1.0.0')), ReleaseStage.stable);
    });

    test('stable 0.x follows rc', () {
      expect(defaultChannelFor(v('0.1.0')), ReleaseStage.rc);
      expect(
        pickUpdate(
          const [ReleaseInfo(tag: 'v0.1.1'), ReleaseInfo(tag: 'v1.0.0-rc.1')],
          channel: defaultChannelFor(v('0.1.0')),
          running: v('0.1.0'),
        )?.tag,
        'v1.0.0-rc.1',
      );
    });

    test('old alpha installation receives 0.1.0', () {
      expect(v('0.1.0') > v('0.1.0-alpha.45'), isTrue);
      expect(
        pickUpdate(
          const [
            ReleaseInfo(tag: 'v0.1.0'),
            ReleaseInfo(tag: 'v0.1.0-alpha.45'),
          ],
          channel: defaultChannelFor(v('0.1.0-alpha.45')),
          running: v('0.1.0-alpha.45'),
        )?.tag,
        'v0.1.0',
      );
    });

    test('alpha bekommt alles Neuere, ohne Entwürfe', () {
      expect(
        pickUpdate(
          releases,
          channel: ReleaseStage.alpha,
          running: v('0.1.0-alpha.2'),
        )?.tag,
        'v1.0.0-rc.1',
      );
    });

    test('stabil ignoriert Vorabversionen', () {
      expect(
        pickUpdate(
          releases,
          channel: ReleaseStage.stable,
          running: v('0.1.0-alpha.2'),
        ),
        isNull,
      );
    });

    test('nichts Neueres -> kein Update', () {
      expect(
        pickUpdate(
          releases,
          channel: ReleaseStage.beta,
          running: v('1.0.0-rc.1'),
        ),
        isNull,
      );
    });
  });
}
