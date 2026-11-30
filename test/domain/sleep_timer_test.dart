import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/track.dart';

import '../support/test_doubles.dart';

void main() {
  final t0 = DateTime(2026, 11, 18, 22);

  group('start', () {
    test('minutes: end = now + minutes', () {
      final s = SleepTimerLogic.start(const SleepTimerMinutes(30), t0);
      expect(s.isActive, isTrue);
      expect(s.endsAt, t0.add(const Duration(minutes: 30)));
    });

    test('off and minutes <= 0 yield inactive', () {
      expect(
        SleepTimerLogic.start(const SleepTimerOff(), t0).isActive,
        isFalse,
      );
      expect(
        SleepTimerLogic.start(const SleepTimerMinutes(0), t0).isActive,
        isFalse,
      );
      expect(
        SleepTimerLogic.start(const SleepTimerMinutes(-5), t0).endsAt,
        isNull,
      );
    });

    test('end of song uses ends_at of the title', () {
      final end = t0.add(const Duration(minutes: 2, seconds: 10));
      final s = SleepTimerLogic.start(
        const SleepTimerEndOfSong(),
        t0,
        currentTrack: Track(artist: 'A', title: 'T', endsAt: end),
      );
      expect(s.isActive, isTrue);
      expect(s.endsAt, end);
    });

    test('end of song without or with a past ends_at: active, end unknown', () {
      final none = SleepTimerLogic.start(const SleepTimerEndOfSong(), t0);
      expect(none.isActive, isTrue);
      expect(none.endsAt, isNull);
      final past = SleepTimerLogic.start(
        const SleepTimerEndOfSong(),
        t0,
        currentTrack: Track(
          artist: 'A',
          title: 'T',
          endsAt: t0.subtract(const Duration(seconds: 1)),
        ),
      );
      expect(past.isActive, isTrue);
      expect(past.endsAt, isNull);
      expect(SleepTimerLogic.remaining(past, t0), isNull);
      expect(SleepTimerLogic.isExpired(past, t0), isFalse);
    });

    test('presets like the web app', () {
      expect(SleepTimerLogic.presetMinutes, <int>[15, 30, 45, 60]);
    });
  });

  group('remaining time with FakeClock', () {
    test('counts down and stops at zero', () {
      final clock = FakeClock(t0);
      final s = SleepTimerLogic.start(const SleepTimerMinutes(15), clock.now());
      expect(
        SleepTimerLogic.remaining(s, clock.now()),
        const Duration(minutes: 15),
      );
      clock.advance(const Duration(minutes: 10));
      expect(
        SleepTimerLogic.remaining(s, clock.now()),
        const Duration(minutes: 5),
      );
      expect(SleepTimerLogic.isExpired(s, clock.now()), isFalse);
      clock.advance(const Duration(minutes: 5));
      expect(SleepTimerLogic.remaining(s, clock.now()), Duration.zero);
      expect(SleepTimerLogic.isExpired(s, clock.now()), isTrue);
      clock.advance(const Duration(hours: 1));
      expect(SleepTimerLogic.remaining(s, clock.now()), Duration.zero);
      expect(SleepTimerLogic.isExpired(s, clock.now()), isTrue);
    });

    test('cancel: no timer, no remaining time, never expired', () {
      final s = SleepTimerLogic.start(const SleepTimerMinutes(15), t0);
      final cancelled = SleepTimerLogic.cancel();
      expect(cancelled.isActive, isFalse);
      expect(s.isActive, isTrue);
      expect(SleepTimerLogic.remaining(cancelled, t0), isNull);
      expect(
        SleepTimerLogic.isExpired(cancelled, t0.add(const Duration(days: 1))),
        isFalse,
      );
      expect(SleepTimerLogic.fadeFactor(cancelled, t0), 1);
      expect(SleepTimerLogic.fadeStartsAt(cancelled), isNull);
    });
  });

  group('fade out 20 s before the end', () {
    final s = SleepTimerLogic.start(const SleepTimerMinutes(15), t0);
    final end = s.endsAt!;

    test('fade starts exactly 20 s before the end', () {
      expect(SleepTimerLogic.fadeLead, const Duration(seconds: 20));
      expect(
        SleepTimerLogic.fadeStartsAt(s),
        end.subtract(const Duration(seconds: 20)),
      );
    });

    test('full volume before the fade, then linear to 0', () {
      expect(SleepTimerLogic.fadeFactor(s, t0), 1);
      expect(
        SleepTimerLogic.fadeFactor(
          s,
          end.subtract(const Duration(seconds: 20)),
        ),
        1,
      );
      expect(
        SleepTimerLogic.fadeFactor(
          s,
          end.subtract(const Duration(seconds: 10)),
        ),
        closeTo(0.5, 1e-9),
      );
      expect(
        SleepTimerLogic.fadeFactor(s, end.subtract(const Duration(seconds: 5))),
        closeTo(0.25, 1e-9),
      );
      expect(SleepTimerLogic.fadeFactor(s, end), 0);
      expect(
        SleepTimerLogic.fadeFactor(s, end.add(const Duration(seconds: 3))),
        0,
      );
    });

    test('timer under 20 s starts directly in the fade', () {
      final short = SleepTimerState(
        mode: const SleepTimerMinutes(1),
        endsAt: t0.add(const Duration(seconds: 10)),
      );
      expect(SleepTimerLogic.fadeFactor(short, t0), closeTo(0.5, 1e-9));
    });
  });

  group('value objects', () {
    test('modes and state are value-equal', () {
      expect(const SleepTimerMinutes(15), const SleepTimerMinutes(15));
      expect(const SleepTimerMinutes(15), isNot(const SleepTimerMinutes(30)));
      expect(
        const SleepTimerMinutes(15).hashCode,
        const SleepTimerMinutes(15).hashCode,
      );
      expect(const SleepTimerOff(), const SleepTimerOff());
      expect(const SleepTimerOff().hashCode, const SleepTimerOff().hashCode);
      expect(const SleepTimerEndOfSong(), const SleepTimerEndOfSong());
      expect(
        const SleepTimerEndOfSong().hashCode,
        const SleepTimerEndOfSong().hashCode,
      );
      expect(const SleepTimerOff(), isNot(const SleepTimerEndOfSong()));
      final a = SleepTimerState(mode: const SleepTimerMinutes(15), endsAt: t0);
      final b = SleepTimerState(mode: const SleepTimerMinutes(15), endsAt: t0);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.copyWith(endsAt: t0.add(const Duration(seconds: 1))), isNot(a));
      expect(a.copyWith(mode: const SleepTimerOff()).isActive, isFalse);
    });
  });
}
