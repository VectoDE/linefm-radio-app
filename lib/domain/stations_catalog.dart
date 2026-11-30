import 'dart:ui' show Color;

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Current station list.
///
/// The only source is config/stations.yaml: main() loads the bundled version
/// before the first frame (`loadBundledStations`); afterwards a reloaded,
/// validated version replaces the list at runtime ([applyStations]). Whoever
/// displays the list listens to [stationsCatalogListenable] (or
/// `stationsCatalogProvider`); whoever only needs it right now (next/previous,
/// deep link, alarm) reads [stationsCatalog].
///
/// Only active stations are in the list; hidden ones (`"aktiv": false`)
/// behave like removed ones, but their slugs stay stored in favorites and
/// reappear as soon as the station is back.
final ValueNotifier<List<Station>> _catalog = ValueNotifier<List<Station>>(
  const <Station>[],
);

/// Slugs for which the app bundles native logos (Android drawable
/// `auto_station_<slug>`, iOS image `station_<slug>`): exactly the stations
/// of the bundled file with `logoDatei`.
Set<String> _nativeLogoSlugs = const <String>{};

/// Logo files that this app version bundles.
Set<String> _bundledLogoAssets = const <String>{};

/// The displayed stations in file order. Never empty once main() has loaded
/// the bundled file.
List<Station> get stationsCatalog => _catalog.value;

/// Notifies on every change of the station list.
ValueListenable<List<Station>> get stationsCatalogListenable => _catalog;

/// Station with slug [slug] from the current list, otherwise null (also for
/// removed or hidden stations).
Station? stationBySlug(String slug) {
  for (final s in _catalog.value) {
    if (s.slug == slug) return s;
  }
  return null;
}

/// Station for an alarm: the configured one, otherwise (removed or hidden)
/// the first in the list. An alarm should wake in any case; the alarm page
/// shows a hint for this.
Station alarmStationFor(String slug) =>
    stationBySlug(slug) ?? _catalog.value.first;

/// Placeholder for stored entries (e.g. song favorites) of a station that is
/// no longer in the list: slug as name, neutral color. Only displayed, never
/// played.
Station unknownStation(String slug, {String? logoUrl}) => Station(
  slug: slug,
  displayName: slug,
  color: const Color(0xFF5B6475),
  logoUrl: logoUrl ?? '',
);

/// Does the app bundle a native logo for [station] (Android Auto, home
/// screen widget, CarPlay)? Otherwise these show a neutral placeholder.
bool hasNativeStationLogo(Station station) =>
    _nativeLogoSlugs.contains(station.slug);

/// Logo files of this app version (for validating reloaded lists).
Set<String> get bundledStationLogoAssets => _bundledLogoAssets;

/// Converts a validated entry into a station.
Station stationFromConfig(StationConfigEntry entry) => Station(
  slug: entry.slug,
  displayName: entry.name,
  color: Color(entry.color),
  logoUrl: entry.logoUrl,
  logoAsset: entry.logoAsset,
);

/// Installs the bundled file (main(), once at startup). Throws if it is
/// invalid; CI already prevents that (station list check).
void installBundledStations(StationsConfigResult result) {
  if (!result.ok) {
    throw StateError(
      'Bundled station list invalid: ${result.errors.join('; ')}',
    );
  }
  _bundledLogoAssets = <String>{
    for (final e in result.entries)
      if (e.logoAsset != null) e.logoAsset!,
  };
  _nativeLogoSlugs = <String>{
    for (final e in result.entries)
      if (e.logoAsset != null) e.slug,
  };
  _catalog.value = List<Station>.unmodifiable(
    result.active.map(stationFromConfig),
  );
}

/// Replaces the station list with a validated version. Empty lists are never
/// accepted. Returns true if something changed.
bool applyStations(List<Station> next) {
  if (next.isEmpty || sameStationList(next, _catalog.value)) return false;
  _catalog.value = List<Station>.unmodifiable(next);
  return true;
}

/// Same stations with the same details in the same order?
bool sameStationList(List<Station> a, List<Station> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!a[i].sameAs(b[i])) return false;
  }
  return true;
}

/// Tests only: set the list and native logos directly.
@visibleForTesting
void setStationsForTest(
  List<Station> stations, {
  Set<String>? nativeLogoSlugs,
}) {
  _nativeLogoSlugs =
      nativeLogoSlugs ??
      <String>{
        for (final s in stations)
          if (s.logoAsset != null) s.slug,
      };
  _bundledLogoAssets = <String>{
    for (final s in stations)
      if (s.logoAsset != null) s.logoAsset!,
  };
  _catalog.value = List<Station>.unmodifiable(stations);
}
