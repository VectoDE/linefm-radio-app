part of 'itunes_artwork.dart';

class ArtworkResult {
  const ArtworkResult({this.artworkUrl, this.trackViewUrl});

  /// 600x600 cover.
  final String? artworkUrl;

  /// Apple Music link of the match.
  final String? trackViewUrl;

  Map<String, Object?> toJson() => <String, Object?>{
    if (artworkUrl != null) 'a': artworkUrl,
    if (trackViewUrl != null) 'v': trackViewUrl,
  };

  static ArtworkResult? fromJson(Object? json) {
    if (json is! Map) return null;
    final a = json['a'];
    final v = json['v'];
    return ArtworkResult(
      artworkUrl: a is String ? a : null,
      trackViewUrl: appleMusicUrlOrNull(v),
    );
  }
}

/// iTunes cover lookup with throttling and cache.
abstract interface class ArtworkService {
  /// `null` = no cover found (the caller falls back to the station logo or
  /// the slug tile).
  Future<ArtworkResult?> lookup(Track track, {bool priority = false});
}

/// Without iTunes search: only a cover the laut.fm API already delivers
/// (setting "load covers" off).
class ApiCoverOnlyArtworkService implements ArtworkService {
  const ApiCoverOnlyArtworkService();

  @override
  Future<ArtworkResult?> lookup(Track track, {bool priority = false}) async {
    final cover = track.artworkUrl;
    return cover == null || cover.isEmpty
        ? null
        : ArtworkResult(artworkUrl: cover);
  }
}

/// Persistent storage for the cover cache (JSON text). Matches
/// `PrefsStore.readCoverCache`/`writeCoverCache`, e.g.:
/// `CoverCacheStore(read: prefs.readCoverCache, write: prefs.writeCoverCache)`.
class CoverCacheStore {
  const CoverCacheStore({required this.read, required this.write});

  final String? Function() read;
  final Future<void> Function(String json) write;
}

class _CacheItem {
  const _CacheItem(this.result, this.expiresAt);

  /// `null` = miss (cached negatively).
  final ArtworkResult? result;
  final DateTime expiresAt;
}

class _Job {
  _Job(this.key, this.track);

  final String key;
  final Track track;
  final Completer<ArtworkResult?> completer = Completer<ArtworkResult?>();
}
