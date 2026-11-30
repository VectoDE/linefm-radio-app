import 'package:linefm_radio/domain/track.dart';

/// Sleep timer mode.
sealed class SleepTimerMode {
  const SleepTimerMode();
}

final class SleepTimerOff extends SleepTimerMode {
  const SleepTimerOff();

  @override
  bool operator ==(Object other) => other is SleepTimerOff;

  @override
  int get hashCode => (SleepTimerOff).hashCode;
}

final class SleepTimerMinutes extends SleepTimerMode {
  const SleepTimerMinutes(this.minutes);
  final int minutes;

  @override
  bool operator ==(Object other) =>
      other is SleepTimerMinutes && other.minutes == minutes;

  @override
  int get hashCode => Object.hash(SleepTimerMinutes, minutes);
}

/// Stops at the end of the current song (uses `ends_at` from the API).
final class SleepTimerEndOfSong extends SleepTimerMode {
  const SleepTimerEndOfSong();

  @override
  bool operator ==(Object other) => other is SleepTimerEndOfSong;

  @override
  int get hashCode => (SleepTimerEndOfSong).hashCode;
}

class SleepTimerState {
  const SleepTimerState({this.mode = const SleepTimerOff(), this.endsAt});

  final SleepTimerMode mode;

  /// Time at which playback ends. For [SleepTimerEndOfSong] `null` if the
  /// end of the song is unknown; the service then stops at the next track
  /// change.
  final DateTime? endsAt;

  bool get isActive => mode is! SleepTimerOff;

  SleepTimerState copyWith({SleepTimerMode? mode, DateTime? endsAt}) =>
      SleepTimerState(mode: mode ?? this.mode, endsAt: endsAt ?? this.endsAt);

  @override
  bool operator ==(Object other) =>
      other is SleepTimerState && other.mode == mode && other.endsAt == endsAt;

  @override
  int get hashCode => Object.hash(mode, endsAt);
}

/// Pure calculation logic of the sleep timer. Time always comes in as a
/// parameter (`Clock.now()`), so everything is testable without a real
/// clock.
class SleepTimerLogic {
  const SleepTimerLogic._();

  /// How long before the end the fade-out starts.
  static const Duration fadeLead = Duration(seconds: 20);

  /// Choices in the settings (web app: off/15/30/45/60 minutes).
  static const List<int> presetMinutes = <int>[15, 30, 45, 60];

  /// State without a running timer.
  static const SleepTimerState off = SleepTimerState();

  /// Starts a timer. Minutes <= 0 mean "off". For "end of song",
  /// `currentTrack.endsAt` counts if it lies in the future; otherwise the end
  /// is unknown ([SleepTimerState.endsAt] `null`).
  static SleepTimerState start(
    SleepTimerMode mode,
    DateTime now, {
    Track? currentTrack,
  }) => switch (mode) {
    SleepTimerOff() => off,
    SleepTimerMinutes(:final minutes) =>
      minutes <= 0
          ? off
          : SleepTimerState(
              mode: mode,
              endsAt: now.add(Duration(minutes: minutes)),
            ),
    SleepTimerEndOfSong() => SleepTimerState(
      mode: mode,
      endsAt: _futureOrNull(currentTrack?.endsAt, now),
    ),
  };

  /// Cancel.
  static SleepTimerState cancel() => off;

  /// Remaining time, never negative. `null` for an inactive timer or an
  /// unknown end.
  static Duration? remaining(SleepTimerState state, DateTime now) {
    final end = state.endsAt;
    if (!state.isActive || end == null) return null;
    final left = end.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// End reached (only when the end is known).
  static bool isExpired(SleepTimerState state, DateTime now) {
    final left = remaining(state, now);
    return left != null && left == Duration.zero;
  }

  /// Time from which the volume fades out.
  static DateTime? fadeStartsAt(SleepTimerState state) {
    final end = state.endsAt;
    if (!state.isActive || end == null) return null;
    return end.subtract(fadeLead);
  }

  /// Volume factor 1.0 to 0.0: full until [fadeLead] before the end, then
  /// linear down to 0. Without an active timer or with an unknown end: 1.0.
  static double fadeFactor(SleepTimerState state, DateTime now) {
    final left = remaining(state, now);
    if (left == null || left >= fadeLead) return 1;
    return left.inMicroseconds / fadeLead.inMicroseconds;
  }

  static DateTime? _futureOrNull(DateTime? t, DateTime now) =>
      t != null && t.isAfter(now) ? t : null;
}
