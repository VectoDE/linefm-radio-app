import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';

/// Before main() has loaded the bundled list the catalog is empty and no
/// native logos are known.
void main() {
  test('initial state is empty', () {
    expect(stationsCatalog, isEmpty);
    expect(stationsCatalogListenable.value, isEmpty);
    expect(bundledStationLogoAssets, isEmpty);
    expect(hasNativeStationLogo(unknownStation('x')), isFalse);
  });
}
