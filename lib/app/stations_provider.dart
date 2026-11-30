import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';

/// Current station list for the UI. Rebuilds as soon as a reloaded version
/// changes the list; the station list, favorite stations, alarm selection and
/// active station listen to it.
final stationsCatalogProvider = Provider<List<Station>>((ref) {
  void changed() => ref.invalidateSelf();
  stationsCatalogListenable.addListener(changed);
  ref.onDispose(() => stationsCatalogListenable.removeListener(changed));
  return stationsCatalog;
});
