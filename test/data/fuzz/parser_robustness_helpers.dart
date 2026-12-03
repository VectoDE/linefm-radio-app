import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'random_input.dart';

/// Fixed seed; with `--dart-define=FUZZ_SEED=<n>` a different
/// run can be produced locally, CI always uses this value.
const int seed = int.fromEnvironment('FUZZ_SEED', defaultValue: 20261121);

/// Iterations per synchronous property (can be raised locally via FUZZ_RUNS).
/// Source: environment variable FUZZ_RUNS (CI), otherwise --dart-define, otherwise 2000.
final int runs =
    int.tryParse(Platform.environment['FUZZ_RUNS'] ?? '') ??
    const int.fromEnvironment('FUZZ_RUNS', defaultValue: 2000);

const List<String> lautKeys = <String>[
  'artist',
  'title',
  'track',
  'name',
  'live',
  'started_at',
  'ends_at',
  'album',
  'station',
  'length',
  'cover',
  'url',
  'artwork',
  'image',
  'album_image',
  'artist_name',
  'performer',
  'stream_url',
  'type',
  'id',
  'day',
  'hour',
  'end_time',
  'description',
  'color',
  'shuffled',
];

const List<String> itunesKeys = <String>[
  'resultCount',
  'results',
  'artistName',
  'trackName',
  'artworkUrl100',
  'trackViewUrl',
  'kind',
  'wrapperType',
];

const List<String> slugs = <String>['linefm', 'linefmrap', 'fobfm'];

bool isHttpUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && (uri.isScheme('https') || uri.isScheme('http'));
}

/// Runs [body] and reports an exception with seed, iteration and
/// input so that the case is reproducible.
T noThrow<T>(String what, int run, Object? input, T Function() body) {
  try {
    return body();
  } on Object catch (e) {
    fail(
      '$what threw ${e.runtimeType} (seed $seed, run $run): $e\n'
      'input: ${describe(input)}',
    );
  }
}

/// Real responses from test/fixtures as a starting point for mutations.
List<String> fixtures(String dir) => <String>[
  for (final f in Directory(dir).listSync())
    if (f is File && f.path.endsWith('.json')) f.readAsStringSync(),
];

/// Runs [body] with `print` silenced. The YAML parser prints a warning for
/// some random inputs (for example an unknown directive), which the CI log
/// gate counts as a warning.
T quietly<T>(T Function() body) => runZoned(
  body,
  zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {}),
);
