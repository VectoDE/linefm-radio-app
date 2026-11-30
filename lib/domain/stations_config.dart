// Station list as a configuration file.
//
// Free of Flutter (dart:convert and package:yaml): the app (at startup and
// when reloading) and tool/check_config.dart use the same validation, so
// there is exactly one validation rule.
//
// Format: YAML with comments, see config/stations.yaml (JSON is accepted too
// as a subset of YAML):
//   schemaVersion: 1
//   sender:
//     - kuerzel: linefm
//       name: "LineFM +MAIN"
//       farbe: "#4B4B7D"
//       logo: https://cdn.linefm.de/images/icons/main.png
//       logoDatei: assets/images/stations/main.png
//       aktiv: true
// Order in the file = order in the app. The app derives stream and API
// addresses from the slug (stream.laut.fm, api.laut.fm); they are
// deliberately not in the file.
import 'dart:convert';

import 'package:yaml/yaml.dart';

part 'stations_config_validator.dart';

/// The only supported version of the format.
const int stationsConfigSchemaVersion = 1;

/// Maximum file size in bytes (checked before and while reading).
const int stationsConfigMaxBytes = 64 * 1024;

/// Maximum number of stations (active and hidden together).
const int stationsConfigMaxStations = 50;

/// Maximum length of a display name in characters.
const int stationNameMaxLength = 40;

/// Maximum length of a logo address.
const int stationLogoUrlMaxLength = 512;

/// Hosts from which station logos may be loaded. Lives in the code (fixed at
/// build time), not in the file: whoever edits the file cannot add foreign
/// image servers. Both are also in the CSP (img-src) of the web app.
const Set<String> stationLogoHosts = <String>{
  'cdn.linefm.de',
  'assets.laut.fm',
};

/// Slug at laut.fm: lowercase letters, digits, `_` and `-`.
final RegExp stationSlugPattern = RegExp(r'^[a-z0-9_-]{1,64}$');

/// Logo file bundled with the app.
final RegExp stationLogoAssetPattern = RegExp(
  r'^assets/images/stations/[a-z0-9_-]{1,64}\.png$',
);

final RegExp _colorPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Control characters and bidi direction control characters that do not
/// belong in a display name.
final RegExp _unsafeChars = RegExp(
  '[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFEFF]',
);

/// Checks the format of a slug (without comparing it to the list).
bool isValidStationSlug(String slug) => stationSlugPattern.hasMatch(slug);

/// A station from the file.
class StationConfigEntry {
  const StationConfigEntry({
    required this.slug,
    required this.name,
    required this.color,
    required this.logoUrl,
    this.logoAsset,
    this.active = true,
    this.line,
  });

  final String slug;
  final String name;

  /// Color as an ARGB value (alpha always 0xFF).
  final int color;
  final String logoUrl;

  /// Bundled logo, null if none.
  final String? logoAsset;

  /// false = temporarily hidden.
  final bool active;

  /// Line of the entry in the file (for messages).
  final int? line;
}

/// A validation message, with the line when known.
class StationsConfigIssue {
  const StationsConfigIssue(this.message, {this.line});

  final String message;
  final int? line;

  @override
  String toString() => line == null ? message : 'Line $line: $message';
}

/// Validation result. The list may only be used when [ok] is true.
class StationsConfigResult {
  const StationsConfigResult({
    this.entries = const <StationConfigEntry>[],
    this.errors = const <StationsConfigIssue>[],
    this.notes = const <StationsConfigIssue>[],
  });

  /// All stations in file order, including hidden ones.
  final List<StationConfigEntry> entries;
  final List<StationsConfigIssue> errors;

  /// Notes that do not make the file invalid.
  final List<StationsConfigIssue> notes;

  bool get ok => errors.isEmpty && active.isNotEmpty;

  /// The displayed stations in file order.
  List<StationConfigEntry> get active => <StationConfigEntry>[
    for (final e in entries)
      if (e.active) e,
  ];
}

/// Validates the file as bytes: size and UTF-8 before parsing.
StationsConfigResult parseStationsConfigBytes(
  List<int> bytes, {
  Set<String>? knownLogoAssets,
}) {
  if (bytes.length > stationsConfigMaxBytes) {
    return const StationsConfigResult(
      errors: <StationsConfigIssue>[
        StationsConfigIssue(
          'The file is larger than ${stationsConfigMaxBytes ~/ 1024} KB.',
        ),
      ],
    );
  }
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    return const StationsConfigResult(
      errors: <StationsConfigIssue>[
        StationsConfigIssue(
          'The file is not saved as UTF-8. Save it as UTF-8.',
        ),
      ],
    );
  }
  return parseStationsConfig(text, knownLogoAssets: knownLogoAssets);
}

/// Validates the file as text.
///
/// [knownLogoAssets]: logo files that this app bundles. If the set is given
/// (reloaded version), an unknown `logoDatei` is not treated as an error but
/// left out: older app versions simply do not have new files and then show
/// the logo from the address.
StationsConfigResult parseStationsConfig(
  String text, {
  Set<String>? knownLogoAssets,
}) {
  if (utf8.encode(text).length > stationsConfigMaxBytes) {
    return const StationsConfigResult(
      errors: <StationsConfigIssue>[
        StationsConfigIssue(
          'The file is larger than ${stationsConfigMaxBytes ~/ 1024} KB.',
        ),
      ],
    );
  }
  final _Node root;
  try {
    root = _readYaml(text);
  } on _ParseError catch (e) {
    return StationsConfigResult(
      errors: <StationsConfigIssue>[
        StationsConfigIssue(e.message, line: e.line),
      ],
    );
  }
  return _Validator(knownLogoAssets).run(root);
}
