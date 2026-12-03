import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorites/favorites_import.dart';
import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

import 'alarm_schedule_helpers.dart';

/// Edge cases of the pure domain code that the feature tests never reach.
void main() {
  group('ScheduleDay', () {
    test('weekday matches DateTime and parsing is tolerant', () {
      expect(ScheduleDay.mon.weekday, DateTime.monday);
      expect(ScheduleDay.sun.weekday, DateTime.sunday);
      expect(ScheduleDay.tryParse(' WED '), ScheduleDay.wed);
      expect(ScheduleDay.tryParse('funday'), isNull);
      expect(ScheduleDay.tryParse(3), isNull);
    });
  });

  test('CoverCacheLimit converts megabytes to bytes', () {
    expect(CoverCacheLimit.mb20.bytes, 20 * 1024 * 1024);
    expect(CoverCacheLimit.mb100.bytes, 100 * 1024 * 1024);
  });

  group('LocalScheduleEntry', () {
    test('name and description come from the slot', () {
      const slot = ScheduleSlot(
        name: 'Show',
        description: 'About the show',
        day: ScheduleDay.wed,
        startHour: 18,
      );
      final entry = LocalSchedule.week(
        const <ScheduleSlot>[slot],
        DateTime.utc(2026, 1, 14, 12),
        toLocal: (utc) => utc,
      ).single;
      expect(entry.name, 'Show');
      expect(entry.description, 'About the show');
      expect(entry.end, isNull);
    });
  });

  group('AlarmRule', () {
    test('toJson writes the fixed date only when set', () {
      final at = DateTime(2026, 11, 19, 7);
      expect(rule().toJson().containsKey('firesAt'), isFalse);
      expect(
        rule().copyWith(firesAt: at).toJson()['firesAt'],
        at.toIso8601String(),
      );
    });
  });

  group('AlarmSchedule.withFiresAt', () {
    final now = DateTime(2026, 11, 19, 6);

    test('keeps an unchanged one-off date, replaces a changed one', () {
      final fixed = AlarmSchedule.withFiresAt(
        <AlarmRule>[rule()],
        const <AlarmRule>[],
        now,
      ).single;
      expect(fixed.firesAt, isNotNull);
      final kept = AlarmSchedule.withFiresAt(
        <AlarmRule>[fixed],
        <AlarmRule>[fixed],
        now.add(const Duration(minutes: 5)),
      ).single;
      expect(kept.firesAt, fixed.firesAt);
      final moved = AlarmSchedule.withFiresAt(
        <AlarmRule>[fixed.copyWith(minute: 30)],
        <AlarmRule>[fixed],
        now,
      ).single;
      expect(moved.firesAt!.minute, 30);
    });

    test('changed switch or repeat state recomputes or clears the date', () {
      final fixed = AlarmSchedule.withFiresAt(
        <AlarmRule>[rule()],
        const <AlarmRule>[],
        now,
      ).single;
      final wasOff = fixed.copyWith(enabled: false);
      expect(
        AlarmSchedule.withFiresAt(
          <AlarmRule>[fixed],
          <AlarmRule>[wasOff],
          now,
        ).single.firesAt,
        isNotNull,
      );
      final wasRepeating = fixed.copyWith(weekdays: const <int>{1});
      expect(
        AlarmSchedule.withFiresAt(
          <AlarmRule>[fixed],
          <AlarmRule>[wasRepeating],
          now,
        ).single.firesAt,
        isNotNull,
      );
      final sameTimeOtherHour = fixed.copyWith(hour: 9);
      expect(
        AlarmSchedule.withFiresAt(
          <AlarmRule>[fixed],
          <AlarmRule>[sameTimeOtherHour],
          now,
        ).single.firesAt,
        isNotNull,
      );
      expect(
        AlarmSchedule.withFiresAt(
          <AlarmRule>[
            fixed.copyWith(weekdays: const <int>{1}),
            wasOff,
          ],
          const <AlarmRule>[],
          now,
        ).map((r) => r.firesAt),
        everyElement(isNull),
      );
    });
  });

  group('Station.sameAs', () {
    const base = Station(
      slug: 'a',
      displayName: 'A',
      color: Color(0xFF000000),
      logoUrl: 'https://cdn.linefm.de/a.png',
      logoAsset: 'assets/a.png',
    );

    Station variant({
      String slug = 'a',
      String name = 'A',
      int color = 0xFF000000,
      String logo = 'https://cdn.linefm.de/a.png',
      String? asset = 'assets/a.png',
    }) => Station(
      slug: slug,
      displayName: name,
      color: Color(color),
      logoUrl: logo,
      logoAsset: asset,
    );

    test('every detail counts', () {
      expect(base.sameAs(variant()), isTrue);
      expect(base.sameAs(variant(slug: 'b')), isFalse);
      expect(base.sameAs(variant(name: 'B')), isFalse);
      expect(base.sameAs(variant(color: 1)), isFalse);
      expect(
        base.sameAs(variant(logo: 'https://cdn.linefm.de/b.png')),
        isFalse,
      );
      expect(base.sameAs(variant(asset: null)), isFalse);
      expect(base.id, 'a');
      expect(base.fallbackStreamUrl, 'https://stream.laut.fm/a');
    });
  });

  group('station catalog', () {
    final one = unknownStation('x');
    final two = unknownStation('y');

    test('changes are detected, empty and equal lists are refused', () {
      final before = List<Station>.of(stationsCatalog);
      addTearDown(() => setStationsForTest(before));
      expect(applyStations(const <Station>[]), isFalse);
      expect(applyStations(before), isFalse);
      expect(applyStations(<Station>[one]), isTrue);
      expect(applyStations(<Station>[one]), isFalse);
      expect(applyStations(<Station>[two]), isTrue);
      expect(applyStations(<Station>[one, two]), isTrue);
      expect(sameStationList(<Station>[one], <Station>[one, two]), isFalse);
      expect(stationBySlug('x'), one);
      expect(stationBySlug('nope'), isNull);
      expect(alarmStationFor('nope'), stationsCatalog.first);
      expect(alarmStationFor('y'), two);
    });

    test('native logos follow the bundled list', () {
      final before = List<Station>.of(stationsCatalog);
      addTearDown(() => setStationsForTest(before));
      setStationsForTest(<Station>[one], nativeLogoSlugs: <String>{'x'});
      expect(hasNativeStationLogo(one), isTrue);
      expect(hasNativeStationLogo(two), isFalse);
    });

    test('the bundled list exposes its logo assets', () {
      expect(bundledStationLogoAssets, isNotEmpty);
    });
  });

  group('FavoritesImport text lines', () {
    test('lines without a station or with unknown stations are skipped', () {
      final result = FavoritesImport.parse(
        'Artist - Song (${stationsCatalog.first.displayName})\n'
        'Artist - Song (${stationsCatalog.first.displayName})\n'
        'Other - Tune ( )\n'
        'Other - Tune (Unknown FM)\n'
        'garbage line\n'
        '\n',
      );
      expect(result.favorites, hasLength(1));
      expect(result.skipped, 3);
    });

    test('a station is found by its slug as well', () {
      final result = FavoritesImport.parse(
        'Artist - Song (${stationsCatalog.first.slug})\n',
      );
      expect(result.favorites.single.stationSlug, stationsCatalog.first.slug);
    });
  });

  group('stations config text', () {
    test('an oversized file is refused before parsing', () {
      final r = parseStationsConfig('#' * (stationsConfigMaxBytes + 1));
      expect(r.errors.single.message, contains('larger than'));
    });

    test('top level and station entries must be objects', () {
      expect(
        parseStationsConfig('- a\n- b\n').errors.single.message,
        contains('top-level fields'),
      );
      final r = parseStationsConfig('schemaVersion: 1\nsender:\n  - plain\n');
      expect(
        r.errors.map((e) => e.message),
        contains(contains('must contain fields')),
      );
    });

    test('each missing field names an example', () {
      final r = parseStationsConfig(
        'schemaVersion: 1\nsender:\n  - kuerzel: abc\n',
      );
      final text = r.errors.map((e) => e.message).join('\n');
      expect(text, contains('Example: "name"'));
      expect(text, contains('Example: "farbe"'));
      expect(text, contains('Example: "logo"'));
    });

    test('a value without quotation marks has no example for other keys', () {
      final r = parseStationsConfig(
        'schemaVersion: 1\nsender:\n  - kuerzel: 5\n',
      );
      expect(
        r.errors.map((e) => e.message),
        contains(contains('"kuerzel" must be in quotation marks.')),
      );
    });

    test('logo address problems', () {
      expect(logoUrlProblem(''), contains('empty'));
      expect(
        logoUrlProblem('x' * (stationLogoUrlMaxLength + 1)),
        contains('too long'),
      );
      expect(logoUrlProblem('/relative'), contains('not a valid address'));
      expect(
        logoUrlProblem('http://cdn.linefm.de/a.png'),
        contains('https://'),
      );
      expect(
        logoUrlProblem('https://user@cdn.linefm.de/a.png'),
        contains('user name'),
      );
      expect(
        logoUrlProblem('https://cdn.linefm.de:8443/a.png'),
        contains('port'),
      );
      expect(
        logoUrlProblem('https://evil.example/a.png'),
        contains('hosted on'),
      );
      expect(logoUrlProblem('https://cdn.linefm.de/'), contains('image file'));
      expect(logoUrlProblem('https://cdn.linefm.de:443/a.png'), isNull);
    });
  });

  group('more edge cases', () {
    test('a one-off with a fixed date rings only at that date', () {
      final at = DateTime(2026, 11, 19, 7);
      final fixed = rule().copyWith(firesAt: at);
      expect(
        AlarmSchedule.nextOccurrence(fixed, DateTime(2026, 11, 19, 6)),
        at,
      );
      expect(
        AlarmSchedule.nextOccurrence(fixed, DateTime(2026, 11, 19, 8)),
        isNull,
      );
    });

    test('LocalSchedule.week converts with the device zone by default', () {
      const slot = ScheduleSlot(
        name: 'Show',
        day: ScheduleDay.wed,
        startHour: 18,
      );
      final entry = LocalSchedule.week(const <ScheduleSlot>[
        slot,
      ], DateTime.utc(2026, 1, 14, 12)).single;
      expect(entry.start.isUtc, isFalse);
    });

    test('PlayerUiState.copyWith replaces only the given fields', () {
      const base = PlayerUiState();
      final station = unknownStation('x');
      final next = base.copyWith(
        status: PlayerStatus.playing,
        station: station,
        volume: 0.5,
      );
      expect(next.isPlaying, isTrue);
      expect(next.station, station);
      expect(next.volume, 0.5);
      final same = next.copyWith();
      expect(same.status, PlayerStatus.playing);
      expect(same.station, station);
      expect(same.volume, 0.5);
    });

    test('sleep timer modes compare by value', () {
      expect(const SleepTimerOff(), const SleepTimerOff());
      expect(const SleepTimerOff().hashCode, const SleepTimerOff().hashCode);
      expect(const SleepTimerEndOfSong(), const SleepTimerEndOfSong());
      expect(
        const SleepTimerEndOfSong().hashCode,
        const SleepTimerEndOfSong().hashCode,
      );
      expect(const SleepTimerEndOfSong() == const SleepTimerOff(), isFalse);
      final minutes = <int>[5, 10];
      final runtime = SleepTimerMinutes(minutes.first);
      expect(runtime, SleepTimerMinutes(minutes.first));
      expect(runtime.hashCode, SleepTimerMinutes(minutes.first).hashCode);
      expect(runtime == SleepTimerMinutes(minutes.last), isFalse);
      expect(runtime == const SleepTimerOff(), isFalse);
    });
  });
}
