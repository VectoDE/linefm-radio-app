/// Wait times for automatic reconnects after network loss
/// (spec 3.3: up to 5 attempts after 2/4/8/16/30 s).
class ReconnectPolicy {
  const ReconnectPolicy({
    this.delays = const <Duration>[
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
      Duration(seconds: 16),
      Duration(seconds: 30),
    ],
  });

  final List<Duration> delays;

  int get maxAttempts => delays.length;

  /// Wait time before attempt [attempt] (0-based) or `null` if
  /// all attempts are used up.
  Duration? delayFor(int attempt) {
    if (attempt < 0 || attempt >= delays.length) return null;
    return delays[attempt];
  }
}
