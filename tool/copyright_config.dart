// Reads the copyright settings (first year, continuing or fixed) from
// config/copyright.yaml, or config/copyright.example.yaml when the real file is
// missing. One source for the web build (tool/web_postbuild.dart) and the macOS
// generator (tool/copyright_xcconfig.dart); cmake/copyright.cmake reads the
// same files. tool/check_config.dart validates the file with the same limits.
import 'dart:io';

import 'package:yaml/yaml.dart';

/// Lowest and highest accepted first year.
const int copyrightMinYear = 1990;
const int copyrightMaxYear = 2100;

/// The two files, the real one first. Relative to the project folder.
const List<String> copyrightConfigFiles = <String>[
  'config/copyright.yaml',
  'config/copyright.example.yaml',
];

/// Thrown for a missing or invalid copyright setting.
class CopyrightConfigException implements Exception {
  CopyrightConfigException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// First year and whether the range continues to the build year.
class CopyrightConfig {
  const CopyrightConfig({required this.firstYear, required this.continuing});

  final int firstYear;
  final bool continuing;

  /// Parses [text]; [source] only names the file in error messages.
  factory CopyrightConfig.parse(String text, {String source = 'copyright'}) {
    final Object? data;
    try {
      data = loadYaml(text);
    } on YamlException catch (e) {
      throw CopyrightConfigException('$source: not valid YAML (${e.message})');
    }
    if (data is! YamlMap) {
      throw CopyrightConfigException('$source: expected "key: value" lines');
    }
    for (final key in data.keys) {
      if (key != 'firstYear' && key != 'continuing') {
        throw CopyrightConfigException('$source: unknown key "$key"');
      }
    }
    final year = data['firstYear'];
    if (year is! int || year < copyrightMinYear || year > copyrightMaxYear) {
      throw CopyrightConfigException(
        '$source: firstYear must be a year between '
        '$copyrightMinYear and $copyrightMaxYear',
      );
    }
    final continuing = data['continuing'];
    if (continuing is! bool) {
      throw CopyrightConfigException(
        '$source: continuing must be true or false (without quotes)',
      );
    }
    return CopyrightConfig(firstYear: year, continuing: continuing);
  }

  /// Loads the first existing file of [copyrightConfigFiles] below [root].
  factory CopyrightConfig.load([String root = '.']) {
    for (final name in copyrightConfigFiles) {
      final file = File('$root/$name');
      if (file.existsSync()) {
        return CopyrightConfig.parse(file.readAsStringSync(), source: name);
      }
    }
    throw CopyrightConfigException(
      'none of ${copyrightConfigFiles.join(', ')} exists',
    );
  }

  /// Year range of the line for a build at [build]: `2026` when fixed or when
  /// the build year is not later, otherwise `2026-2027`.
  String years(DateTime build) => continuing && build.year > firstYear
      ? '$firstYear-${build.year}'
      : '$firstYear';
}
