import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/api/laut_parsers.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Track change message of the WebSocket, already filtered to our slugs.
class SongChange {
  const SongChange({
    required this.stationSlug,
    required this.track,
    this.isLive = false,
  });

  final String stationSlug;
  final Track track;

  /// The station is currently running a live show (see `LautSong`).
  final bool isLive;
}

/// State of the WebSocket connection.
enum SongChangeSocketState {
  /// Not connected and not wanted.
  idle,
  connecting,
  connected,

  /// Connection lost, next attempt scheduled with backoff.
  reconnecting,

  /// Off for [WebSocketSongChangeSocket.cooldown] after
  /// [WebSocketSongChangeSocket.maxFailures] failures in a row; polling
  /// only.
  coolingDown,

  /// The traffic guard switched it off (budget exceeded or platform not
  /// allowed); polling only.
  blockedByTraffic,
}

/// WebSocket wss://api.laut.fm/song_change.ws.json with reconnect and
/// traffic guard.
abstract interface class SongChangeSocket {
  Stream<SongChange> get changes;

  Future<void> connect();

  Future<void> close();
}

/// Traffic guard for the track change WebSocket.
///
/// Measurement 2026-11-18 (10 min): the channel delivers the changes of ALL
/// laut.fm stations, about 1 frame per second averaging about 37 KB,
/// together about 2.2 MB/min (roughly as much as the 256 kbit/s audio stream
/// itself). That is more than 20 times above the threshold of 100 KB/min for
/// metered connections.
///
/// Owner decision (2026-11-19): the WebSocket is off on ALL platforms
/// (`WS_ENABLED=false`). Track changes come from the ends_at timer plus
/// polling. The code stays behind the switch; if it is switched on
/// deliberately, the following also applies: never on Android and iOS (native
/// and mobile browser) because mobile data cannot be detected; on desktop
/// only while the volume in the sliding 60 s window stays below
/// [maxKbPerMinute].
class TrafficGuard {
  TrafficGuard({
    this.maxKbPerMinute = defaultDesktopBudgetKbPerMinute,
    bool? platformAllowed,
    this._clock = const SystemClock(),
  }) : platformAllowed = platformAllowed ?? platformAllowsWebSocket();

  /// Threshold for metered (mobile) connections.
  static const int meteredThresholdKbPerMinute = 100;

  /// Budget on desktop: about twice the measured volume. If the laut.fm
  /// channel keeps growing, the guard switches to polling.
  static const int defaultDesktopBudgetKbPerMinute = 4500;

  final int maxKbPerMinute;
  final bool platformAllowed;
  final Clock _clock;
  final List<(DateTime, int)> _samples = <(DateTime, int)>[];

  /// `true` only on desktop platforms (native or browser).
  static bool platformAllowsWebSocket([TargetPlatform? platform]) {
    switch (platform ?? defaultTargetPlatform) {
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
        return true;
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return false;
    }
  }

  void record(int bytes) {
    _samples.add((_clock.now(), bytes));
    _trim();
  }

  /// Bytes in the sliding 60 s window, converted to KB/min.
  double get kbPerMinute {
    _trim();
    var sum = 0;
    for (final (_, bytes) in _samples) {
      sum += bytes;
    }
    return sum / 1024;
  }

  bool get exceeded => kbPerMinute > maxKbPerMinute;

  bool get allowed => platformAllowed && !exceeded;

  void reset() => _samples.clear();

  void _trim() {
    final cutoff = _clock.now().subtract(const Duration(minutes: 1));
    _samples.removeWhere((s) => s.$1.isBefore(cutoff));
  }
}

typedef WebSocketConnector = WebSocketChannel Function(Uri uri);

/// Real WebSocket connection. Only create it when `AppConfig.wsEnabled` is
/// explicitly `true` (off by default, see [TrafficGuard]).
///
/// - Frames are JSONL (several changes per frame); only lines of our
///   stations are parsed.
/// - Reconnect with exponential backoff 2 s -> 60 s plus jitter; after
///   [maxFailures] failures in a row a pause of [cooldown].
/// - [TrafficGuard] checks platform and volume; when exceeded, the
///   connection is dropped and only retried after [cooldown].
class WebSocketSongChangeSocket implements SongChangeSocket {
  WebSocketSongChangeSocket({
    Uri? uri,
    Set<String>? slugs,
    WebSocketConnector? connector,
    TrafficGuard? guard,
    Random? random,
    this.minBackoff = const Duration(seconds: 2),
    this.maxBackoff = const Duration(seconds: 60),
    this.cooldown = const Duration(minutes: 10),
    this.maxFailures = 3,
  }) : uri = uri ?? Uri.parse('wss://api.laut.fm/song_change.ws.json'),
       _fixedSlugs = slugs,
       _connector = connector ?? WebSocketChannel.connect,
       guard = guard ?? TrafficGuard(),
       _random = random ?? Random();

  final Uri uri;

  /// Slugs whose track changes count: fixed (tests) or the current station
  /// list (including reloaded stations).
  Set<String> get slugs {
    final fixed = _fixedSlugs;
    if (fixed != null) return fixed;
    final list = stationsCatalog;
    if (!identical(list, _slugSource)) {
      _slugSource = list;
      _catalogSlugs = <String>{for (final s in list) s.slug};
    }
    return _catalogSlugs;
  }

  final Set<String>? _fixedSlugs;
  List<Object>? _slugSource;
  Set<String> _catalogSlugs = const <String>{};
  final TrafficGuard guard;
  final Duration minBackoff;
  final Duration maxBackoff;
  final Duration cooldown;
  final int maxFailures;
  final WebSocketConnector _connector;
  final Random _random;

  final StreamController<SongChange> _changes =
      StreamController<SongChange>.broadcast();
  final StreamController<SongChangeSocketState> _states =
      StreamController<SongChangeSocketState>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _sub;
  Timer? _retry;
  bool _wanted = false;
  bool _receivedSinceOpen = false;
  int _failures = 0;
  SongChangeSocketState _state = SongChangeSocketState.idle;

  @override
  Stream<SongChange> get changes => _changes.stream;

  Stream<SongChangeSocketState> get states => _states.stream;

  SongChangeSocketState get state => _state;

  /// `true` while track changes can arrive live.
  bool get isLive => _state == SongChangeSocketState.connected;

  @override
  Future<void> connect() async {
    _wanted = true;
    if (_channel != null || _retry != null) return;
    await _open();
  }

  @override
  Future<void> close() async {
    _wanted = false;
    _retry?.cancel();
    _retry = null;
    _failures = 0;
    await _teardown();
    _setState(SongChangeSocketState.idle);
  }

  /// Releases all resources; unusable afterwards.
  Future<void> dispose() async {
    await close();
    await _changes.close();
    await _states.close();
  }

  Future<void> _open() async {
    if (!guard.allowed) {
      _blockByTraffic();
      return;
    }
    _setState(SongChangeSocketState.connecting);
    _receivedSinceOpen = false;
    final WebSocketChannel channel;
    try {
      channel = _connector(uri);
      _channel = channel;
      await channel.ready;
    } on Object catch (e) {
      logError('WebSocket: connection failed', e);
      await _teardown();
      _onLost();
      return;
    }
    if (!_wanted || _channel != channel) {
      _closeQuietly(channel);
      return;
    }
    _setState(SongChangeSocketState.connected);
    _sub = channel.stream.listen(
      _onMessage,
      onError: (Object e) => logError('WebSocket: error', e),
      onDone: () async {
        await _teardown();
        _onLost();
      },
      cancelOnError: false,
    );
  }

  /// Largest accepted WebSocket frame. A JSONL line with one song change is
  /// far below this, so bigger frames are dropped unread instead of decoded.
  static const int maxMessageBytes = 64 * 1024;

  void _onMessage(Object? data) {
    // The cap counts UTF-8 bytes, not UTF-16 code units: a String of
    // maxMessageBytes characters can be up to four times as large on the wire.
    // The UTF-16 length is a lower bound of the UTF-8 length, so an oversized
    // string is rejected without encoding it.
    final int bytes;
    if (data is String) {
      bytes = data.length > maxMessageBytes
          ? data.length
          : utf8.encode(data).length;
    } else if (data is List<int>) {
      bytes = data.length;
    } else {
      return;
    }
    _receivedSinceOpen = true;
    _failures = 0;
    // Dropped frames count against the traffic budget too, otherwise a flood
    // of oversized frames would never trip it.
    guard.record(bytes);
    if (guard.exceeded) {
      logInfo(
        'WebSocket: traffic budget exceeded '
        '(${guard.kbPerMinute.round()} KB/min), switching to polling',
      );
      unawaited(_teardown().then((_) => _blockByTraffic()));
      return;
    }
    if (bytes > maxMessageBytes) {
      logInfo('WebSocket: message too large, dropped');
      return;
    }
    final String text = data is String
        ? data
        : utf8.decode(data as List<int>, allowMalformed: true);
    for (final song in LautParsers.parseSongChangeFrame(text, slugs)) {
      _changes.add(
        SongChange(
          stationSlug: song.stationSlug!,
          track: song.track,
          isLive: song.isLive,
        ),
      );
    }
  }

  void _onLost() {
    if (!_wanted) {
      _setState(SongChangeSocketState.idle);
      return;
    }
    _failures = _receivedSinceOpen ? 1 : _failures + 1;
    if (_failures >= maxFailures) {
      _failures = 0;
      _setState(SongChangeSocketState.coolingDown);
      _schedule(cooldown);
      return;
    }
    _setState(SongChangeSocketState.reconnecting);
    _schedule(backoffFor(_failures));
  }

  /// Wait before attempt number [failures] (from 1), capped, without jitter.
  Duration backoffFor(int failures) {
    final factor = 1 << (failures - 1).clamp(0, 16);
    var delay = minBackoff * factor;
    if (delay > maxBackoff) delay = maxBackoff;
    final jitterMs = _random.nextInt(1000);
    return delay + Duration(milliseconds: jitterMs);
  }

  void _blockByTraffic() {
    _setState(SongChangeSocketState.blockedByTraffic);
    // Platform blocked: no retry. Budget: try again after the pause.
    if (guard.platformAllowed && _wanted) {
      _schedule(cooldown, resetGuard: true);
    }
  }

  void _schedule(Duration delay, {bool resetGuard = false}) {
    _retry?.cancel();
    _retry = Timer(delay, () {
      _retry = null;
      if (resetGuard) guard.reset();
      unawaited(_open());
    });
  }

  Future<void> _teardown() async {
    final sub = _sub;
    final channel = _channel;
    _sub = null;
    _channel = null;
    await sub?.cancel();
    if (channel != null) _closeQuietly(channel);
  }

  /// Do not await: for a connection that never came up, `sink.close()` may
  /// never return.
  static void _closeQuietly(WebSocketChannel channel) {
    unawaited(channel.sink.close().then<void>((_) {}, onError: (Object _) {}));
  }

  void _setState(SongChangeSocketState s) {
    if (_state == s) return;
    _state = s;
    if (!_states.isClosed) _states.add(s);
  }
}
