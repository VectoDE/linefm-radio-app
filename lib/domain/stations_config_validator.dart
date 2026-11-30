part of 'stations_config.dart';

// ---------------------------------------------------------------------------
// Validation of the contents
// ---------------------------------------------------------------------------

class _Validator {
  _Validator(this._knownLogoAssets);

  final Set<String>? _knownLogoAssets;
  final List<StationsConfigIssue> _errors = <StationsConfigIssue>[];
  final List<StationsConfigIssue> _notes = <StationsConfigIssue>[];

  void _error(String message, int line) =>
      _errors.add(StationsConfigIssue(message, line: line));

  static const Set<String> _topKeys = <String>{
    'hinweis',
    'schemaVersion',
    'sender',
  };
  static const Set<String> _entryKeys = <String>{
    'kuerzel',
    'name',
    'farbe',
    'logo',
    'logoDatei',
    'aktiv',
  };

  /// Unknown fields are almost always typos ("nmae" instead of "name").
  void _unknownKeys(Map<String, _Node> map, Set<String> allowed, String where) {
    for (final entry in map.entries) {
      if (allowed.contains(entry.key)) continue;
      final lower = entry.key.toLowerCase();
      final guess = allowed.firstWhere(
        (k) => _close(k.toLowerCase(), lower),
        orElse: () => '',
      );
      _error(
        '$where: The app does not know the field "${entry.key}".'
        '${guess.isEmpty ? '' : ' Did you mean "$guess"?'}'
        ' Allowed fields: ${allowed.join(', ')}.',
        entry.value.line,
      );
    }
  }

  /// Same letters in a different order, or the same length with at most two
  /// differing characters.
  static bool _close(String a, String b) {
    if ((a.split('')..sort()).join() == (b.split('')..sort()).join()) {
      return true;
    }
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) diff++;
    }
    return diff <= 2;
  }

  StationsConfigResult run(_Node root) {
    final top = root.object;
    if (top == null) {
      _error(
        'The file must contain the top-level fields schemaVersion and sender.',
        root.line,
      );
      return _result(const <StationConfigEntry>[]);
    }
    _unknownKeys(top, _topKeys, 'The file');
    final version = top['schemaVersion'];
    if (version == null) {
      _error('"schemaVersion" is missing. Add "schemaVersion": 1.', root.line);
    } else if (version.value != stationsConfigSchemaVersion) {
      _error(
        '"schemaVersion" must be $stationsConfigSchemaVersion. '
        'The app does not know any other version.',
        version.line,
      );
    }
    final list = top['sender'];
    if (list == null) {
      _error('The list "sender" is missing.', root.line);
      return _result(const <StationConfigEntry>[]);
    }
    final items = list.array;
    if (items == null) {
      _error(
        '"sender" must be a list: each station starts with "- ".',
        list.line,
      );
      return _result(const <StationConfigEntry>[]);
    }
    if (items.length > stationsConfigMaxStations) {
      _error(
        '${items.length} stations are listed, at most '
        '$stationsConfigMaxStations are allowed.',
        list.line,
      );
      return _result(const <StationConfigEntry>[]);
    }
    final entries = <StationConfigEntry>[];
    final seen = <String, int>{};
    for (var i = 0; i < items.length; i++) {
      final entry = _entry(items[i], i + 1);
      if (entry == null) continue;
      final before = seen[entry.slug];
      if (before != null) {
        _error(
          'The slug "${entry.slug}" already appears on line $before. '
          'Each station may appear only once.',
          entry.line ?? items[i].line,
        );
        continue;
      }
      seen[entry.slug] = entry.line ?? items[i].line;
      entries.add(entry);
    }
    if (_errors.isEmpty && !entries.any((e) => e.active)) {
      _error(
        'No station is active. At least one station must be shown.',
        list.line,
      );
    }
    return _result(entries);
  }

  StationsConfigResult _result(List<StationConfigEntry> entries) =>
      StationsConfigResult(
        entries: _errors.isEmpty
            ? List<StationConfigEntry>.unmodifiable(entries)
            : const <StationConfigEntry>[],
        errors: List<StationsConfigIssue>.unmodifiable(_errors),
        notes: List<StationsConfigIssue>.unmodifiable(_notes),
      );

  StationConfigEntry? _entry(_Node node, int number) {
    final map = node.object;
    if (map == null) {
      _error(
        'Station $number must contain fields such as kuerzel and name.',
        node.line,
      );
      return null;
    }
    final before = _errors.length;
    _unknownKeys(map, _entryKeys, 'Station $number');

    final slug = _string(map, 'kuerzel', node, number);
    if (slug != null && !stationSlugPattern.hasMatch(slug.value as String)) {
      _error(
        '"kuerzel" may only contain lowercase letters (a-z), digits, "_" and '
        '"-" and be at most 64 characters long, e.g. "linefmrap". '
        'It is the slug from the laut.fm address.',
        slug.line,
      );
    }

    final nameNode = _string(map, 'name', node, number);
    String? name;
    if (nameNode != null) {
      name = cleanStationName(nameNode.value as String);
      if (name.isEmpty) {
        _error('"name" is empty. Enter the station name.', nameNode.line);
      } else if (name.runes.length > stationNameMaxLength) {
        _error(
          '"name" is too long (${name.runes.length} characters, '
          '$stationNameMaxLength allowed).',
          nameNode.line,
        );
      }
    }

    final colorNode = _string(map, 'farbe', node, number);
    if (colorNode != null &&
        !_colorPattern.hasMatch(colorNode.value as String)) {
      _error(
        'The color must look like #4B4B7D: # and exactly six characters from '
        '0-9 and A-F.',
        colorNode.line,
      );
    }

    final logoNode = _string(map, 'logo', node, number);
    if (logoNode != null) {
      final problem = logoUrlProblem(logoNode.value as String);
      if (problem != null) _error(problem, logoNode.line);
    }

    String? logoAsset;
    final assetNode = map['logoDatei'];
    if (assetNode != null && assetNode.value != null) {
      final value = assetNode.value;
      if (value is! String) {
        _error('"logoDatei" must be in quotation marks.', assetNode.line);
      } else if (value.isEmpty) {
        // Empty = no bundled logo.
      } else if (!stationLogoAssetPattern.hasMatch(value)) {
        _error(
          '"logoDatei" must look like "assets/images/stations/main.png". '
          'For new stations, leave this line out and give only "logo".',
          assetNode.line,
        );
      } else if (_knownLogoAssets != null &&
          !_knownLogoAssets.contains(value)) {
        _notes.add(
          StationsConfigIssue(
            'This app version does not bundle "logoDatei" $value; '
            'it shows the logo from the address.',
            line: assetNode.line,
          ),
        );
      } else {
        logoAsset = value;
      }
    }

    var active = true;
    final activeNode = map['aktiv'];
    if (activeNode != null) {
      final value = activeNode.value;
      if (value is bool) {
        active = value;
      } else {
        _error(
          '"aktiv" may only be true (show) or false (hide), without '
          'quotation marks.',
          activeNode.line,
        );
      }
    }

    if (_errors.length != before ||
        slug == null ||
        name == null ||
        colorNode == null ||
        logoNode == null) {
      return null;
    }
    final hex = (colorNode.value as String).substring(1);
    return StationConfigEntry(
      slug: slug.value as String,
      name: name,
      color: 0xFF000000 | int.parse(hex, radix: 16),
      logoUrl: logoNode.value as String,
      logoAsset: logoAsset,
      active: active,
      line: node.line,
    );
  }

  _Node? _string(Map<String, _Node> map, String key, _Node owner, int number) {
    final node = map[key];
    if (node == null) {
      _error('Station $number is missing "$key".${_example(key)}', owner.line);
      return null;
    }
    if (node.value is! String) {
      _error(
        '"$key" must be in quotation marks.${_example(key)}',
        node.line,
      );
      return null;
    }
    return node;
  }

  static String _example(String key) => switch (key) {
    'kuerzel' => ' Example: "kuerzel": "linefmrap"',
    'name' => ' Example: "name": "LineFM +RAP"',
    'farbe' => ' Example: "farbe": "#FF0084"',
    'logo' => ' Example: "logo": "https://cdn.linefm.de/images/icons/rap.png"',
    _ => '',
  };
}

/// Display name as plain text: control and direction characters removed,
/// whitespace collapsed, edges trimmed.
String cleanStationName(String raw) =>
    raw.replaceAll(_unsafeChars, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// null if the logo address is allowed, otherwise the message.
String? logoUrlProblem(String value) {
  const hosts = 'cdn.linefm.de or assets.laut.fm';
  if (value.isEmpty) return '"logo" is empty. Enter the address of the logo.';
  if (value.length > stationLogoUrlMaxLength) {
    return '"logo" is too long (at most $stationLogoUrlMaxLength characters).';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.isAbsolute) {
    return '"logo" is not a valid address. It must start with https://.';
  }
  if (uri.scheme != 'https') {
    return '"logo" must start with https://.';
  }
  if (uri.userInfo.isNotEmpty || (uri.hasPort && uri.port != 443)) {
    return '"logo" must not contain a user name or a port.';
  }
  if (!stationLogoHosts.contains(uri.host.toLowerCase())) {
    return '"logo" must be hosted on $hosts (found: ${uri.host}).';
  }
  if (uri.path.isEmpty || uri.path == '/') {
    return '"logo" must point to an image file.';
  }
  return null;
}

// ---------------------------------------------------------------------------
// YAML into nodes with line numbers
// ---------------------------------------------------------------------------
//
// The file is YAML with comments (JSON is valid YAML and is accepted too).
// package:yaml provides lines and reports duplicate keys. Against bloated
// files (anchors/aliases, "billion laughs") the conversion limits depth and
// node count.

class _Node {
  _Node(this.value, this.line, {this.object, this.array});

  final Object? value;
  final int line;
  final Map<String, _Node>? object;
  final List<_Node>? array;
}

class _ParseError implements Exception {
  _ParseError(this.message, this.line);

  final String message;
  final int? line;
}

const int _maxDepth = 16;
const int _maxNodes = 5000;

_Node _readYaml(String text) {
  final YamlNode doc;
  try {
    doc = loadYamlNode(text);
  } on YamlException catch (e) {
    final span = e.span;
    throw _ParseError(
      'The file is not valid YAML: ${e.message}. Common causes: '
      'wrong indentation (always two spaces, no tabs) or a color without '
      'quotation marks ("#4B4B7D").',
      span == null ? null : span.start.line + 1,
    );
  }
  var count = 0;
  _Node convert(YamlNode node, int depth) {
    if (++count > _maxNodes || depth > _maxDepth) {
      throw _ParseError(
        'The file is nested too deeply or is too large.',
        node.span.start.line + 1,
      );
    }
    final line = node.span.start.line + 1;
    if (node is YamlMap) {
      final map = <String, _Node>{};
      for (final entry in node.nodes.entries) {
        final key = entry.key;
        final keyValue = key is YamlNode ? key.value : key;
        if (keyValue is! String) {
          throw _ParseError('Field names must be text.', line);
        }
        map[keyValue] = convert(entry.value, depth + 1);
      }
      return _Node(null, line, object: map);
    }
    if (node is YamlList) {
      return _Node(
        null,
        line,
        array: <_Node>[for (final n in node.nodes) convert(n, depth + 1)],
      );
    }
    return _Node(node.value, line);
  }

  return convert(doc, 0);
}
