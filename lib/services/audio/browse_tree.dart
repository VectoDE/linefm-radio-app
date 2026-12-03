import 'dart:ui' show Locale;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';

/// Returns the image of a station in the car menu.
typedef StationArtUri = Uri Function(Station station);

/// Folder of the car menu (Android Auto and CarPlay, decision 49).
enum AutoMenuSection { favoriteStations, stations, recent }

/// A folder of the car menu with its stations. Platform-neutral, so that
/// Android Auto ([BrowseTree.children]) and CarPlay (channel
/// `de.linefm.app/carplay`) show the same three entries.
class AutoMenuFolder {
  const AutoMenuFolder({
    required this.section,
    required this.title,
    required this.stations,
  });

  final AutoMenuSection section;
  final String title;
  final List<Station> stations;

  /// Node ID in the browse tree.
  String get id => switch (section) {
    AutoMenuSection.favoriteStations => BrowseTree.favoriteStationsId,
    AutoMenuSection.stations => BrowseTree.stationsId,
    AutoMenuSection.recent => BrowseTree.recentId,
  };

  /// For the CarPlay channel: `{id, title, stations: [{id, slug, title,
  /// logoAsset, logoUrl}]}`.
  Map<String, Object> toJson() => <String, Object>{
    'id': id,
    'title': title,
    'stations': <Map<String, String>>[
      for (final s in stations)
        <String, String>{
          'id': s.id,
          'slug': s.slug,
          'title': s.displayName,
          'logoAsset': s.logoAsset ?? '',
          'logoUrl': s.logoUrl,
        },
    ],
  };
}

/// Folder names of the car menu (localized by the caller).
class AutoMenuTitles {
  const AutoMenuTitles({
    required this.favoriteStations,
    required this.stations,
    required this.recent,
  });

  /// Titles from the ARB files.
  factory AutoMenuTitles.fromLocalizations(AppLocalizations l10n) =>
      AutoMenuTitles(
        favoriteStations: l10n.browseFavoriteStations,
        stations: l10n.browseStations,
        recent: l10n.browseRecent,
      );

  /// Without the caller's input: German (main language of the app).
  factory AutoMenuTitles.fallback() => AutoMenuTitles.fromLocalizations(
    lookupAppLocalizations(const Locale('de')),
  );

  final String favoriteStations;
  final String stations;
  final String recent;
}

/// Android Auto browse tree (spec 2.2): the root always shows
/// three folders in a fixed order: favorite stations, stations, recently
/// heard. Plus search in the station name.
abstract final class BrowseTree {
  static const String rootId = AudioService.browsableRootId;
  static const String favoriteStationsId = 'favorite_stations';
  static const String stationsId = 'stations';

  /// Corresponds to [AudioService.recentRootId]: Android uses the same node
  /// for "Recently played" (resume after restart).
  static const String recentId = AudioService.recentRootId;

  /// Content style hints for Android Auto (androidx.media.utils
  /// `MediaConstants`): 1 = list, 2 = grid.
  static const String contentStylePlayableHint =
      'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT';
  static const String contentStyleBrowsableHint =
      'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT';
  static const int contentStyleList = 1;

  /// Root extra that tells Android Auto the service answers search queries
  /// (`MediaConstants.BROWSER_SERVICE_EXTRAS_KEY_SEARCH_SUPPORTED`). Without
  /// it the car shows no search button.
  static const String searchSupportedKey =
      'android.media.browse.SEARCH_SUPPORTED';

  /// Extras of the browse root: search on, folders as a list, stations as a
  /// grid (same as [folderItem]).
  static const Map<String, dynamic> rootExtras = <String, dynamic>{
    searchSupportedKey: true,
    contentStyleBrowsableHint: contentStyleList,
    contentStylePlayableHint: contentStyleGrid,
  };
  static const int contentStyleGrid = 2;

  /// Package of the app for `android.resource://` images.
  static const String androidPackage = 'de.linefm.app';

  /// Station logo as a bundled Android resource. Android Auto shows only
  /// local images in the menu (`content://` or `android.resource://`), no
  /// web addresses. The drawables `auto_station_<slug>` live in
  /// `android/app/src/main/res/drawable-nodpi/` and are protected in `keep.xml` from
  /// resource shrinking.
  static Uri androidResourceArt(Station station) => Uri.parse(
    'android.resource://$androidPackage/drawable/${androidDrawableName(station)}',
  );

  /// Name of the drawable of a station (lowercase letters and digits only).
  /// Stations without a bundled logo (loaded later) show
  /// the LINEFM logo like the home screen widget; Android Auto cannot show
  /// images from the network.
  static String androidDrawableName(Station station) =>
      hasNativeStationLogo(station)
      ? 'auto_station_${station.slug.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')}'
      : fallbackDrawableName;

  /// Fallback drawable for stations without their own logo.
  static const String fallbackDrawableName = 'auto_station_linefm';

  /// Station logo from the network (iOS, web, notification).
  static Uri remoteArt(Station station) => Uri.parse(station.logoUrl);

  /// Station art for the media session. On the web the bundled logo from the
  /// app's own origin: the logo CDN sends no CORS header, so the browser
  /// refuses to read it from another origin and logs an error. The relative
  /// URL resolves against the document base, like every Flutter asset.
  ///
  /// [web] says whether the app runs in a browser (tests set it).
  static Uri defaultArt(Station station, {bool web = kIsWeb}) {
    final asset = station.logoAsset;
    if (web && asset != null && asset.isNotEmpty) {
      return Uri.parse('assets/$asset');
    }
    return remoteArt(station);
  }

  /// The three folders of the car menu. [favorites] are the remembered stations
  /// (order of the station list), [recent] the last heard station.
  static List<AutoMenuFolder> menu({
    List<Station> favorites = const <Station>[],
    Station? recent,
    AutoMenuTitles? titles,
  }) {
    final names = titles ?? AutoMenuTitles.fallback();
    return <AutoMenuFolder>[
      AutoMenuFolder(
        section: AutoMenuSection.favoriteStations,
        title: names.favoriteStations,
        stations: List<Station>.unmodifiable(favorites),
      ),
      AutoMenuFolder(
        section: AutoMenuSection.stations,
        title: names.stations,
        stations: stationsCatalog,
      ),
      AutoMenuFolder(
        section: AutoMenuSection.recent,
        title: names.recent,
        stations: <Station>[?recent],
      ),
    ];
  }

  /// Children of a node. Unknown nodes return an empty list.
  static List<MediaItem> children(
    String parentId, {
    List<Station> favorites = const <Station>[],
    Station? recent,
    AutoMenuTitles? titles,
    StationArtUri art = remoteArt,
  }) {
    final folders = menu(favorites: favorites, recent: recent, titles: titles);
    if (parentId == rootId) {
      return <MediaItem>[for (final f in folders) folderItem(f)];
    }
    for (final f in folders) {
      if (f.id == parentId) {
        return <MediaItem>[
          for (final s in f.stations) stationItem(s, art: art(s)),
        ];
      }
    }
    return const <MediaItem>[];
  }

  /// Folder entry (not playable); stations in it as a grid.
  static MediaItem folderItem(AutoMenuFolder folder) => MediaItem(
    id: folder.id,
    title: folder.title,
    playable: false,
    extras: const <String, dynamic>{
      contentStylePlayableHint: contentStyleGrid,
      contentStyleBrowsableHint: contentStyleList,
    },
  );

  /// Stations whose name or slug contains [query] (case
  /// insensitive, "LineFM +" is ignored if needed). Empty search = all.
  static List<MediaItem> search(
    String query, {
    StationArtUri art = remoteArt,
  }) => <MediaItem>[
    for (final s in searchStations(query)) stationItem(s, art: art(s)),
  ];

  static List<Station> searchStations(String query) {
    final q = _normalize(query);
    if (q.isEmpty) return stationsCatalog;
    return <Station>[
      for (final s in stationsCatalog)
        if (_normalize(s.displayName).contains(q) ||
            _normalize(s.slug).contains(q) ||
            q.contains(_normalize(_shortName(s))))
          s,
    ];
  }

  /// MediaItem of a station, optionally with the current title. Without a cover of the
  /// title, [art] shows the station image (default: logo from the network).
  static MediaItem stationItem(Station station, {Track? track, Uri? art}) {
    final hasTrack =
        track != null && (track.title.isNotEmpty || track.artist.isNotEmpty);
    final cover = hasTrack ? track.artworkUrl : null;
    return MediaItem(
      id: station.slug,
      title: hasTrack ? track.title : station.displayName,
      artist: hasTrack ? track.artist : null,
      album: station.displayName,
      displayTitle: hasTrack ? track.title : station.displayName,
      displaySubtitle: hasTrack ? track.artist : null,
      displayDescription: station.displayName,
      artUri: cover != null && cover.isNotEmpty
          ? Uri.parse(cover)
          : (art ?? defaultArt(station)),
      isLive: true,
      extras: <String, dynamic>{'stationId': station.id},
    );
  }

  static String _shortName(Station s) => s.displayName.replaceFirst(
    RegExp(r'^LineFM\s*\+', caseSensitive: false),
    '',
  );

  static String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
