import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/core/config/app_config.dart';

/// Kind of legal text. The file names correspond to `assets/legal/{de,en}/`.
enum LegalKind {
  imprint('legal_notice', 'legal-notice'),
  privacy('privacy', 'privacy');

  const LegalKind(this.assetName, this.webPath);

  /// File name without extension (snake_case).
  final String assetName;

  /// Public path segment of the web page (`/legal-notice/`). The asset JSON
  /// carries the same value in its `path` field.
  final String webPath;

  /// Path of the static web page, as link target for the semantics.
  Uri get webUri => Uri(path: '/$webPath/');
}

/// Accessibility statement on the web version (`/accessibility/`, English
/// under `/accessibility/en/`). [lang] as from [legalLanguageFor].
String accessibilityStatementUrl(String webBaseUrl, String lang) {
  final base = webBaseUrl.endsWith('/')
      ? webBaseUrl.substring(0, webBaseUrl.length - 1)
      : webBaseUrl;
  return lang == 'de' ? '$base/accessibility/' : '$base/accessibility/en/';
}

/// Help and support page on the web version (`/support/`, English under
/// `/support/en/`). [lang] as from [legalLanguageFor].
String supportPageUrl(String webBaseUrl, String lang) {
  final base = webBaseUrl.endsWith('/')
      ? webBaseUrl.substring(0, webBaseUrl.length - 1)
      : webBaseUrl;
  return lang == 'de' ? '$base/support/' : '$base/support/en/';
}

enum LegalBlockType { h1, h2, p, ul, link, mail }

/// A block of the legal text JSON (spec 4.7): `h1`, `h2`, `p`, `ul`, `link`,
/// `mail`, optionally with `requires`.
class LegalBlock {
  const LegalBlock({
    required this.type,
    this.text = '',
    this.items = const <String>[],
    this.url = '',
    this.address = '',
    this.requires = const <String>[],
  });

  /// Tolerant: unknown block types yield `null` and are skipped.
  static LegalBlock? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final typeName = json['type'];
    final type = LegalBlockType.values
        .where((t) => t.name == typeName)
        .firstOrNull;
    if (type == null) return null;
    final items = json['items'];
    final requires = json['requires'];
    return LegalBlock(
      type: type,
      text: '${json['text'] ?? ''}',
      items: items is List
          ? <String>[for (final e in items) '$e']
          : const <String>[],
      url: '${json['url'] ?? ''}',
      address: '${json['address'] ?? ''}',
      requires: switch (requires) {
        null => const <String>[],
        final List<Object?> list => <String>[for (final e in list) '$e'],
        _ => <String>['$requires'],
      },
    );
  }

  final LegalBlockType type;
  final String text;
  final List<String> items;
  final String url;
  final String address;

  /// Provider conditions: `umami`, `sentry`, `firebase`, `telemetry`
  /// (at least one), prefix `!` negates. All entries must hold.
  final List<String> requires;
}

/// Loaded and parsed legal text.
class LegalDocument {
  const LegalDocument({
    required this.title,
    required this.updated,
    required this.blocks,
  });

  /// Throws [FormatException] on an invalid structure.
  factory LegalDocument.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Legal text: object expected.');
    }
    final blocks = json['blocks'];
    if (blocks is! List) {
      throw const FormatException('Legal text: "blocks" missing.');
    }
    return LegalDocument(
      title: '${json['title'] ?? ''}',
      updated: '${json['updated'] ?? ''}',
      blocks: <LegalBlock>[
        for (final b in blocks)
          if (LegalBlock.tryFromJson(b) case final LegalBlock block) block,
      ],
    );
  }

  factory LegalDocument.parse(String source) =>
      LegalDocument.fromJson(jsonDecode(source));

  final String title;

  /// Date as in the file (ISO date).
  final String updated;
  final List<LegalBlock> blocks;

  /// Blocks whose `requires` is satisfied for the active providers.
  List<LegalBlock> visibleFor(Set<String> providers) => <LegalBlock>[
    for (final b in blocks)
      if (legalRequirementMet(b.requires, providers)) b,
  ];
}

/// Active telemetry providers from the build configuration, in the keys
/// of the `requires` entries (identical to `tool/gen_legal_html.dart`).
Set<String> activeLegalProviders(AppConfig config) => <String>{
  if (config.umamiConfigured) 'umami',
  if (config.sentryConfigured) 'sentry',
  if (config.firebaseConfigured) 'firebase',
  if (config.googleAnalyticsConfigured) 'ga4',
  if (config.trustpilotConfigured) 'trustpilot',
  if (config.trustpilotWidgetConfigured) 'trustpilot-widget',
};

/// Providers that fall under `telemetry` (dialog "Statistics and
/// error reports"). `ga4` and `trustpilot` have their own consent and do not count here.
const Set<String> legalTelemetryProviders = <String>{
  'umami',
  'sentry',
  'firebase',
};

/// Is the `requires` list satisfied for [providers]? `telemetry` holds if
/// at least one telemetry provider is active (not `ga4`). Empty list =
/// always visible.
bool legalRequirementMet(List<String> requires, Set<String> providers) {
  for (final raw in requires) {
    final negate = raw.startsWith('!');
    final token = negate ? raw.substring(1) : raw;
    final active = token == 'telemetry'
        ? providers.any(legalTelemetryProviders.contains)
        : providers.contains(token);
    if (active == negate) return false;
  }
  return true;
}

/// German stays German, everything else falls back to English.
String legalLanguageFor(Locale locale) =>
    locale.languageCode == 'de' ? 'de' : 'en';

/// Reads files from the assets. Tests override the provider.
typedef LegalAssetLoader = Future<String> Function(String path);

final legalAssetLoaderProvider = Provider<LegalAssetLoader>(
  (ref) => rootBundle.loadString,
);

/// Loads `assets/legal/<lang>/<kind>.json`. If the file is missing or
/// broken, the English version is loaded (fallback English).
Future<LegalDocument> loadLegalDocument(
  LegalAssetLoader load,
  LegalKind kind,
  String lang,
) async {
  Future<LegalDocument> read(String l) async =>
      LegalDocument.parse(await load('assets/legal/$l/${kind.assetName}.json'));
  try {
    return await read(lang);
  } on Object {
    if (lang == 'en') rethrow;
    return read('en');
  }
}

final legalDocumentProvider =
    FutureProvider.family<LegalDocument, ({LegalKind kind, String lang})>(
      (ref, key) => loadLegalDocument(
        ref.watch(legalAssetLoaderProvider),
        key.kind,
        key.lang,
      ),
    );
