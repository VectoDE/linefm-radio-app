import 'dart:async';
import 'dart:io';

import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Runs before every test file: the tests work with a
/// fixed station list (test/fixtures/stations/stations_6.json, state of the
/// six stations when the file was introduced), not with
/// config/stations.yaml. This way no test breaks when the operator adds,
/// removes or reorders stations in the real file; the real
/// file is checked by test/domain/stations_config_test.dart and CI.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  installBundledStations(
    parseStationsConfig(
      File('test/fixtures/stations/stations_6.json').readAsStringSync(),
    ),
  );
  await testMain();
}
