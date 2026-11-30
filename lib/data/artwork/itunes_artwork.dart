import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/core/net/capped_get.dart';
import 'package:linefm_radio/core/net/external_url_policy.dart';
import 'package:linefm_radio/domain/track.dart';

part 'artwork_service.dart';

/// Real implementation against the iTunes Search API.
///
/// - URL like the web app plus `country=DE`, `artworkUrl100` -> `600x600bb`.
/// - Cache key `"artist title".trim().toLowerCase()` (web app).
/// - In-memory LRU with [maxEntries] entries; as many persisted, hits
///   [positiveTtl], misses [negativeTtl].
/// - Throttling: at most [maxParallel] in parallel, at least [minGap]
///   between two request starts, priority before history; on 403/429 a
///   pause of [penalty].
/// - If the track already has a cover from the laut.fm API, it is returned
///   without a request (fallback chain).
/// - Hits are verified: artist and title must match the current track after
///   [normalize] ([matchesTrack]). Otherwise the search counts as a miss and
///   the app shows the station logo. The web app took the first hit
///   unchecked (a Maya the Bee cover for "Zusammen").
/// - Every request aborts after [timeout].
class ItunesArtworkService implements ArtworkService {
  ItunesArtworkService({
    http.Client? client,
    this._clock = const SystemClock(),
    Future<void> Function(Duration)? sleep,
    this.store,
    this.maxEntries = 300,
    this.positiveTtl = const Duration(days: 30),
    this.negativeTtl = const Duration(days: 1),
    this.maxParallel = 2,
    this.minGap = const Duration(milliseconds: 1500),
    this.penalty = const Duration(minutes: 5),
    this.persistDelay = const Duration(seconds: 5),
    this.country = 'DE',
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _sleep = sleep ?? _defaultSleep {
    _load();
  }

  static Future<void> _defaultSleep(Duration d) => Future<void>.delayed(d);

  final CoverCacheStore? store;
  final int maxEntries;
  final Duration positiveTtl;
  final Duration negativeTtl;
  final int maxParallel;
  final Duration minGap;
  final Duration penalty;
  final Duration persistDelay;
  final String country;

  /// Maximum duration of a request; afterwards it counts as a network error.
  final Duration timeout;

  final http.Client _client;
  final Clock _clock;
  final Future<void> Function(Duration) _sleep;

  // LinkedHashMap: insertion order = LRU order.
  final LinkedHashMap<String, _CacheItem> _cache =
      LinkedHashMap<String, _CacheItem>();
  final Map<String, Future<ArtworkResult?>> _inFlight =
      <String, Future<ArtworkResult?>>{};
  final Queue<_Job> _priorityQueue = Queue<_Job>();
  final Queue<_Job> _normalQueue = Queue<_Job>();
  int _running = 0;
  DateTime? _lastStart;
  DateTime? _blockedUntil;
  bool _pumping = false;
  Timer? _persistTimer;

  /// Number of real requests (tests/diagnostics).
  int networkRequests = 0;

  /// Version 2: hits are verified; unverified entries of version 1 are
  /// discarded.
  static const int _cacheVersion = 2;

  /// Largest magnitude that `DateTime.fromMillisecondsSinceEpoch` accepts.
  static const int _maxEpochMs = 8640000000000000;

  static String keyFor(Track track) =>
      '${track.artist} ${track.title}'.trim().toLowerCase();

  /// Web-App: `artworkUrl100.replace("100x100bb", "600x600bb")`.
  static String upscale(String artworkUrl100) =>
      artworkUrl100.replaceFirst('100x100bb', '600x600bb');

  Uri searchUri(Track track) => Uri.https('itunes.apple.com', '/search', {
    'term': '${track.artist} ${track.title}'.trim(),
    'entity': 'song',
    // Several hits so that [matchesTrack] can pick the matching one.
    'limit': '5',
    'country': country,
  });

  @override
  Future<ArtworkResult?> lookup(Track track, {bool priority = false}) {
    final apiCover = track.artworkUrl;
    if (apiCover != null && apiCover.isNotEmpty) {
      return Future<ArtworkResult?>.value(ArtworkResult(artworkUrl: apiCover));
    }
    final key = keyFor(track);
    if (key.isEmpty) return Future<ArtworkResult?>.value();

    final cached = _cache[key];
    if (cached != null) {
      if (_clock.now().isBefore(cached.expiresAt)) {
        _cache
          ..remove(key)
          ..[key] = cached;
        return Future<ArtworkResult?>.value(cached.result);
      }
      _cache.remove(key);
    }

    final running = _inFlight[key];
    if (running != null) {
      if (priority) _promote(key);
      return running;
    }

    final job = _Job(key, track);
    (priority ? _priorityQueue : _normalQueue).add(job);
    // Block body: remove() returns this Future; as the return value of
    // whenComplete it would wait for itself (deadlock).
    final future = job.completer.future.whenComplete(() {
      _inFlight.remove(key);
    });
    _inFlight[key] = future;
    unawaited(_pump());
    return future;
  }

  /// Writes pending changes to storage immediately.
  Future<void> flush() async {
    _persistTimer?.cancel();
    _persistTimer = null;
    await _persist();
  }

  Future<void> dispose() async {
    await flush();
    _client.close();
  }

  void _promote(String key) {
    final job = _normalQueue.where((j) => j.key == key).firstOrNull;
    if (job == null) return;
    _normalQueue.remove(job);
    _priorityQueue.add(job);
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (_running < maxParallel &&
          (_priorityQueue.isNotEmpty || _normalQueue.isNotEmpty)) {
        final now = _clock.now();
        final blocked = _blockedUntil;
        if (blocked != null && now.isBefore(blocked)) {
          // During the penalty pause: answer open requests without a cover,
          // cache nothing negatively.
          for (final job in <_Job>[..._priorityQueue, ..._normalQueue]) {
            job.completer.complete(null);
          }
          _priorityQueue.clear();
          _normalQueue.clear();
          return;
        }
        final last = _lastStart;
        if (last != null) {
          final wait = last.add(minGap).difference(now);
          if (wait > Duration.zero) {
            await _sleep(wait);
            continue;
          }
        }
        final job = _priorityQueue.isNotEmpty
            ? _priorityQueue.removeFirst()
            : _normalQueue.removeFirst();
        _lastStart = _clock.now();
        _running++;
        unawaited(
          _run(job).whenComplete(() {
            _running--;
            unawaited(_pump());
          }),
        );
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _run(_Job job) async {
    try {
      networkRequests++;
      final response = await getCapped(
        _client,
        searchUri(job.track),
        headers: const <String, String>{'Accept': 'application/json'},
        maxBytes: jsonMaxBytes,
      ).timeout(timeout);
      if (response.statusCode == 403 || response.statusCode == 429) {
        _blockedUntil = _clock.now().add(penalty);
        logInfo(
          'iTunes: ${response.statusCode}, pausing ${penalty.inMinutes} min',
        );
        job.completer.complete(null);
        return;
      }
      if (response.statusCode != 200) {
        job.completer.complete(null);
        return;
      }
      final result = parseSearch(
        utf8.decode(response.bodyBytes),
        track: job.track,
      );
      _put(job.key, result);
      job.completer.complete(result);
    } on Object catch (e) {
      // Network error: do not cache, try again later.
      logError('iTunes lookup failed', e);
      if (!job.completer.isCompleted) job.completer.complete(null);
    }
  }

  /// Evaluates an iTunes response; `null` = no hit. With [track] only a
  /// result whose artist and title match counts ([matchesTrack]); without
  /// [track] the first one.
  static ArtworkResult? parseSearch(String body, {Track? track}) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (json is! Map) return null;
    final results = json['results'];
    if (results is! List || results.isEmpty) return null;
    final first = results.whereType<Map<Object?, Object?>>().where((r) {
      if (track == null) return true;
      final artist = r['artistName'];
      final title = r['trackName'];
      return artist is String &&
          title is String &&
          matchesTrack(track, artist: artist, title: title);
    }).firstOrNull;
    if (first == null) return null;
    final art = first['artworkUrl100'];
    final view = first['trackViewUrl'];
    final artworkUrl = art is String && art.startsWith('https://')
        ? upscale(art)
        : null;
    final trackViewUrl = appleMusicUrlOrNull(view);
    if (artworkUrl == null && trackViewUrl == null) return null;
    return ArtworkResult(artworkUrl: artworkUrl, trackViewUrl: trackViewUrl);
  }

  /// Lowercased, bracketed additions ("(feat. X)", "[Remix]") and
  /// punctuation removed, "&"/"and"/"und" unified, whitespace collapsed.
  static String normalize(String value) {
    var v = value.toLowerCase();
    v = v.replaceAll(RegExp(r'[\(\[][^\)\]]*[\)\]]'), ' ');
    v = v.replaceAll(RegExp(r'\s(feat\.?|ft\.?|featuring)\s.*$'), ' ');
    v = v.replaceAll(RegExp(r'\s(&|and|und|x|vs\.?)\s'), ' ');
    v = v.replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ');
    return v.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Does an iTunes result match the current track? Title: equal, or one
  /// starts with the other (additions like "Radio Edit"). Artist: the first
  /// name of the laut.fm artist is contained in the iTunes artist or the
  /// other way round (collaborations are written differently per service).
  static bool matchesTrack(
    Track track, {
    required String artist,
    required String title,
  }) {
    final wantTitle = normalize(track.title);
    final gotTitle = normalize(title);
    if (wantTitle.isEmpty || gotTitle.isEmpty) return false;
    final titleOk =
        wantTitle == gotTitle ||
        gotTitle.startsWith(wantTitle) ||
        wantTitle.startsWith(gotTitle);
    if (!titleOk) return false;
    final wantArtist = normalize(_primaryArtist(track.artist));
    final gotArtist = normalize(artist);
    if (wantArtist.isEmpty || gotArtist.isEmpty) return false;
    return gotArtist.contains(wantArtist) ||
        wantArtist.contains(normalize(_primaryArtist(artist)));
  }

  /// First name of an artist credit ("A & B", "A feat. B", "A, B").
  static String _primaryArtist(String artist) => artist
      .split(
        RegExp(
          r'\s*(,|&|feat\.?|ft\.?|featuring|x|vs\.?|und|and)\s*',
          caseSensitive: false,
        ),
      )
      .first;

  void _put(String key, ArtworkResult? result) {
    final ttl = result?.artworkUrl == null ? negativeTtl : positiveTtl;
    _cache
      ..remove(key)
      ..[key] = _CacheItem(result, _clock.now().add(ttl));
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    _schedulePersist();
  }

  void _schedulePersist() {
    if (store == null || _persistTimer != null) return;
    _persistTimer = Timer(persistDelay, () {
      _persistTimer = null;
      unawaited(_persist());
    });
  }

  Future<void> _persist() async {
    final s = store;
    if (s == null) return;
    final now = _clock.now();
    final data = <String, Object?>{
      'v': _cacheVersion,
      'e': <String, Object?>{
        for (final MapEntry(:key, :value) in _cache.entries)
          if (now.isBefore(value.expiresAt))
            key: <String, Object?>{
              'x': value.expiresAt.millisecondsSinceEpoch,
              if (value.result != null) 'r': value.result!.toJson(),
            },
      },
    };
    try {
      await s.write(jsonEncode(data));
    } on Object catch (e) {
      logError('Cover cache could not be saved', e);
    }
  }

  void _load() {
    final text = store?.read();
    if (text == null || text.isEmpty) return;
    try {
      final json = jsonDecode(text);
      if (json is! Map || json['v'] != _cacheVersion) return;
      final entries = json['e'];
      if (entries is! Map) return;
      final now = _clock.now();
      final loaded = <(String, _CacheItem)>[];
      for (final MapEntry(:key, :value) in entries.entries) {
        if (key is! String || value is! Map) continue;
        final x = value['x'];
        // Outside the DateTime range (+-8.64e15 ms) the constructor would
        // throw a RangeError: discard the entry.
        // (No abs(): it overflows for the smallest int.)
        if (x is! int || x > _maxEpochMs || x < -_maxEpochMs) continue;
        final expiresAt = DateTime.fromMillisecondsSinceEpoch(x);
        if (!now.isBefore(expiresAt)) continue;
        loaded.add((
          key,
          _CacheItem(ArtworkResult.fromJson(value['r']), expiresAt),
        ));
      }
      for (final (key, item) in loaded.skip(
        loaded.length > maxEntries ? loaded.length - maxEntries : 0,
      )) {
        _cache[key] = item;
      }
    } on FormatException {
      // Broken cache: discard it.
    }
  }
}
