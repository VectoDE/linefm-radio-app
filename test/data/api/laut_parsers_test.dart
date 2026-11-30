import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/api/laut_parsers.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';

const _slugs = <String>[
  'linefm',
  'linefmrap',
  'linefmgaming',
  'linefmlofi',
  'radio3fm',
  'fobfm',
];

Object? _fixture(String name) =>
    jsonDecode(File('test/fixtures/laut/$name').readAsStringSync());

void main() {
  group('parseTime', () {
    test('laut.fm format with offset', () {
      final t = LautParsers.parseTime('2026-11-18 21:07:16 +0100')!;
      expect(t.toUtc(), DateTime.utc(2026, 11, 18, 20, 7, 16));
      expect(t.isUtc, isFalse);
    });

    test('laut.fm format with negative offset and colon', () {
      final t = LautParsers.parseTime('2026-03-29 01:59:59 -05:30')!;
      expect(t.toUtc(), DateTime.utc(2026, 3, 29, 7, 29, 59));
    });

    test('ISO-8601 with Z and with offset', () {
      expect(
        LautParsers.parseTime('2026-11-18T20:07:16Z')!.toUtc(),
        DateTime.utc(2026, 11, 18, 20, 7, 16),
      );
      expect(
        LautParsers.parseTime('2026-11-18T21:07:16+01:00')!.toUtc(),
        DateTime.utc(2026, 11, 18, 20, 7, 16),
      );
    });

    test('unusable values -> null', () {
      for (final v in <Object?>[null, '', '  ', 'gestern', 42, <String>[]]) {
        expect(LautParsers.parseTime(v), isNull, reason: '$v');
      }
    });
  });

  group('parseSong with real fixtures', () {
    for (final slug in _slugs) {
      test('$slug current_song', () {
        final song = LautParsers.parseSongDetail(
          _fixture('${slug}_current_song.json'),
        )!;
        expect(song.track.artist, isNotEmpty);
        expect(song.track.title, isNotEmpty);
        expect(song.track.startedAt, isNotNull);
        if (song.isLive) {
          // Live: placeholder end (started_at + 60 s) is discarded.
          expect(song.track.endsAt, isNull);
          expect(song.track.album, isNull);
        } else {
          expect(song.track.endsAt!.isAfter(song.track.startedAt!), isTrue);
        }
      });

      test('$slug last_songs returns exactly 10', () {
        final list = LautParsers.parseSongList(
          _fixture('${slug}_last_songs.json'),
        );
        expect(list, hasLength(10));
        expect(list.every((t) => t.title.isNotEmpty), isTrue);
      });

      test('$slug listeners and stream_url', () {
        expect(
          LautParsers.parseListeners(_fixture('${slug}_listeners.json')),
          isNotNull,
        );
        expect(
          LautParsers.parseStreamUrl(_fixture('$slug.json')),
          startsWith('https://$slug.stream.laut.fm/'),
        );
      });
    }

    test('linefm is live (fixture from 18.11.2026)', () {
      final song = LautParsers.parseSongDetail(
        _fixture('linefm_current_song.json'),
      )!;
      expect(song.isLive, isTrue);
      expect(song.track.artist, 'Mark Ronson & Lykke Li');
      expect(song.track.title, 'Late Night Feelings');
      expect(song.length, isNull);
    });

    test('linefmrap with album and length', () {
      final song = LautParsers.parseSongDetail(
        _fixture('linefmrap_current_song.json'),
      )!;
      expect(song.isLive, isFalse);
      expect(song.track.album, 'Miss E....So Addictive [Explicit]');
      expect(song.length, 236);
      expect(
        song.track.endsAt!.difference(song.track.startedAt!),
        const Duration(minutes: 3, seconds: 57),
      );
      // artist.image is an artist photo, not a cover.
      expect(song.track.artworkUrl, isNull);
    });

    test('live entry in last_songs keeps the corrected end', () {
      final list = LautParsers.parseSongList(
        _fixture('linefm_last_songs.json'),
      );
      // Entry 1 has already ended and has the real length.
      expect(list[1].endsAt, isNotNull);
    });
  });

  group('parseSong tolerant like normalizeTrack', () {
    test('artist as String, fallback artist_name/performer', () {
      expect(
        LautParsers.parseSong(<String, Object?>{'artist': 'A', 'title': 'T'})!
            .artist,
        'A',
      );
      expect(
        LautParsers.parseSong(<String, Object?>{
          'artist_name': 'B',
          'track': 'T',
        })!.artist,
        'B',
      );
      final p = LautParsers.parseSong(<String, Object?>{
        'artist': <String, Object?>{'name': ''},
        'performer': 'C',
        'name': 'N',
      })!;
      expect(p.artist, 'C');
      expect(p.title, 'N');
    });

    test('cover fields in the order of the web app', () {
      expect(
        LautParsers.parseSong(<String, Object?>{
          'title': 'T',
          'cover': <String, Object?>{'url': 'https://x/c.jpg'},
          'image': 'https://x/i.jpg',
        })!.artworkUrl,
        'https://x/c.jpg',
      );
      expect(
        LautParsers.parseSong(<String, Object?>{
          'title': 'T',
          'album_image': 'https://x/a.jpg',
        })!.artworkUrl,
        'https://x/a.jpg',
      );
      expect(
        LautParsers.parseSong(<String, Object?>{
          'title': 'T',
          'cover': 'javascript:alert(1)',
        })!.artworkUrl,
        isNull,
      );
    });

    test('empty or broken data -> null instead of a crash', () {
      for (final v in <Object?>[
        null,
        'x',
        42,
        <Object?>[],
        <String, Object?>{},
        <String, Object?>{'artist': 7, 'title': null},
        <String, Object?>{'title': '  ', 'artist': <String, Object?>{}},
      ]) {
        expect(LautParsers.parseSong(v), isNull, reason: '$v');
      }
      final t = LautParsers.parseSong(<String, Object?>{
        'title': 'T',
        'started_at': 'kaputt',
        'ends_at': 12,
        'album': '',
      })!;
      expect(t.startedAt, isNull);
      expect(t.endsAt, isNull);
      expect(t.album, isNull);
    });

    test('lists skip broken entries', () {
      expect(
        LautParsers.parseSongList(<Object?>[
          null,
          <String, Object?>{'title': 'A'},
          'x',
        ]),
        hasLength(1),
      );
      expect(LautParsers.parseSongList(<String, Object?>{}), isEmpty);
    });

    test('listeners and stream_url tolerant', () {
      expect(LautParsers.parseListeners(3), 3);
      expect(LautParsers.parseListeners('4'), 4);
      expect(LautParsers.parseListeners(-1), isNull);
      expect(LautParsers.parseListeners('x'), isNull);
      expect(
        LautParsers.parseStreamUrl(<String, Object?>{'stream_url': 'ftp://x'}),
        isNull,
      );
      expect(LautParsers.parseStreamUrl(null), isNull);
    });

    test('cleartext media URLs are upgraded to https or rejected', () {
      expect(
        LautParsers.parseStreamUrl(<String, Object?>{
          'stream_url': 'http://stream.laut.fm/linefm',
        }),
        'https://stream.laut.fm/linefm',
      );
      expect(
        LautParsers.parseStreamUrl(<String, Object?>{
          'stream_url': 'http://evil.example/stream',
        }),
        isNull,
      );
      expect(
        LautParsers.parseStreamUrl(<String, Object?>{
          'stream_url': 'http://stream.laut.fm:8000/linefm',
        }),
        isNull,
      );
      expect(
        LautParsers.parseSong(<String, Object?>{
          'title': 'T',
          'image': 'http://is1-ssl.mzstatic.com/a.jpg',
        })!.artworkUrl,
        'https://is1-ssl.mzstatic.com/a.jpg',
      );
      expect(
        LautParsers.parseSong(<String, Object?>{
          'title': 'T',
          'image': 'http://covers.example/a.jpg',
        })!.artworkUrl,
        isNull,
      );
      expect(LautParsers.secureMediaUrl('https://user@x.example/a'), isNull);
      expect(LautParsers.secureMediaUrl('https://x.example/a'), isNotNull);
    });
  });

  group('WebSocket frame (JSONL)', () {
    final ours = _slugs.toSet();

    test('real frame without our stations -> empty', () {
      final frame = File('test/fixtures/laut/ws_frame_sample.jsonl')
          .readAsStringSync();
      expect(frame.split('\n').where((l) => l.isNotEmpty), hasLength(3));
      expect(LautParsers.parseSongChangeFrame(frame, ours), isEmpty);
      expect(
        LautParsers.parseSongChangeFrame(frame, <String>{
          'rbsw2',
        }).single.track.artist,
        'Duo Via Mala',
      );
    });

    test('filters to our slugs, live marker is kept', () {
      final frame = File('test/fixtures/laut/ws_ours.jsonl')
          .readAsLinesSync()
          .map((l) => l.substring(l.indexOf(' ') + 1))
          .join('\n');
      final songs = LautParsers.parseSongChangeFrame(
        '$frame\n{"station":"linefmx","title":"X"}\nkein json "linefm"\n',
        ours,
      );
      expect(songs, hasLength(15));
      expect(songs.every((s) => ours.contains(s.stationSlug)), isTrue);
      final live = songs.where((s) => s.isLive).toList();
      expect(live.map((s) => s.stationSlug).toSet(), <String>{
        'linefm',
        'linefmgaming',
      });
      expect(live.every((s) => s.track.endsAt == null), isTrue);
    });
  });

  group('parseSchedule', () {
    test('all station fixtures yield valid blocks', () {
      for (final slug in _slugs) {
        final raw = File('test/fixtures/laut/${slug}_schedule.json')
            .readAsStringSync();
        final json = raw.trim().isEmpty ? null : jsonDecode(raw);
        final slots = LautParsers.parseSchedule(json);
        if (slug == 'fobfm') {
          expect(slots, isEmpty, reason: 'empty body');
          continue;
        }
        expect(slots, isNotEmpty, reason: slug);
        for (final s in slots) {
          expect(s.name, isNotEmpty);
          expect(s.startHour, inInclusiveRange(0, 23));
        }
      }
    });

    test('rap plan: fields and midnight block', () {
      final slots = LautParsers.parseSchedule(
        _fixture('linefmrap_schedule.json'),
      );
      final first = slots.first;
      expect(first.id, 522428);
      expect(first.name, 'Old School Classics');
      expect(first.day, ScheduleDay.mon);
      expect(first.startHour, 0);
      expect(first.endHour, 11);
      expect(first.colorHex, '#795548');
      expect(first.shuffled, isTrue);
      expect(first.description, isNull);
      final overnight = slots.firstWhere(
        (s) => s.day == ScheduleDay.mon && s.startHour == 21,
      );
      expect(overnight.endHour, 11);
    });

    test('round-the-clock station: end_time null', () {
      final slots = LautParsers.parseSchedule(_fixture('linefm_schedule.json'));
      expect(slots, hasLength(1));
      expect(slots.single.endHour, isNull);
    });

    test('broken entries are tolerated', () {
      final slots = LautParsers.parseSchedule(<Object?>[
        null,
        'x',
        <String, Object?>{'name': 'A', 'day': 'xyz', 'hour': 1},
        <String, Object?>{'name': '', 'day': 'mon', 'hour': 1},
        <String, Object?>{'name': 'B', 'day': 'mon', 'hour': 24},
        <String, Object?>{'name': 'C', 'day': 'mon'},
        <String, Object?>{
          'name': ' D ',
          'day': 'SUN',
          'hour': '7',
          'end_time': 99,
          'color': 'rot',
          'description': '',
          'shuffled': 'ja',
        },
      ]);
      expect(slots, hasLength(1));
      final d = slots.single;
      expect(d.name, 'D');
      expect(d.day, ScheduleDay.sun);
      expect(d.day.weekday, DateTime.sunday);
      expect(d.startHour, 7);
      expect(d.endHour, isNull);
      expect(d.colorHex, isNull);
      expect(d.description, isNull);
      expect(d.shuffled, isNull);
    });

    test('non-list -> empty', () {
      for (final v in <Object?>[null, 1, 'x', <String, Object?>{}]) {
        expect(LautParsers.parseSchedule(v), isEmpty);
      }
    });
  });
}
