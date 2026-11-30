// Reads the copyright settings (first year, continuing or fixed) from
// config/copyright.yaml, or config/copyright.example.yaml when the real file is
// missing. One source for the web build (tool/web_postbuild.dart) and the macOS
// generator (tool/copyright_xcconfig.dart); cmake/copyright.cmake reads the
// same files. tool/check_config.dart validates the file with the same limits.
//
// Only dart: imports: the workflows copy this file next to web_postbuild.dart
// and run it outside the package, where no package: import resolves.
import 'dart:io';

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
    final data = <String, String>{};
    final line = RegExp(r'^([A-Za-z]+):\s*(\S+)\s*$');
    for (final raw in text.split('\n')) {
      final hash = raw.indexOf('#');
      final content = (hash < 0 ? raw : raw.substring(0, hash)).trim();
      if (content.isEmpty) continue;
      final match = line.firstMatch(content);
      if (match == null) {
        throw CopyrightConfigException('$source: expected "key: value" lines');
      }
      final key = match.group(1)!;
      if (key != 'firstYear' && key != 'continuing') {
        throw CopyrightConfigException('$source: unknown key "$key"');
      }
      if (data.containsKey(key)) {
        throw CopyrightConfigException('$source: duplicate key "$key"');
      }
      data[key] = match.group(2)!;
    }
    final yearText = data['firstYear'];
    final year = yearText != null && RegExp(r'^\d{4}$').hasMatch(yearText)
        ? int.parse(yearText)
        : null;
    if (year == null || year < copyrightMinYear || year > copyrightMaxYear) {
      throw CopyrightConfigException(
        '$source: firstYear must be a year between '
        '$copyrightMinYear and $copyrightMaxYear',
      );
    }
    final continuingText = data['continuing'];
    if (continuingText != 'true' && continuingText != 'false') {
      throw CopyrightConfigException(
        '$source: continuing must be true or false (without quotes)',
      );
    }
    return CopyrightConfig(
      firstYear: year,
      continuing: continuingText == 'true',
    );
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
