// Generates the static legal-text pages for the web version (stores, search
// engines) from assets/legal/{de,en}/*.json.
//
// Usage (in the repo root):
//   dart run tool/gen_legal_html.dart [--providers=umami,sentry,firebase,ga4,trustpilot,trustpilot-widget]
//       [--values=legal_values.json] [--base-url=https://app.linefm.de]
//       [--out=web] [--strict] [--fill-assets]
//
// --providers  active telemetry providers (blocks with "requires").
// --values     JSON object placeholder -> value (e.g. BETREIBER_NAME).
// --strict     Exit code 1 while required placeholders are open (empty or
//              whitespace-only values count as open, placeholders not registered
//              in placeholders.json count as required, "required_if"
//              makes optional entries required when a provider is active). Also
//              checks [strictFiles] (security contact, accessibility,
//              code of conduct) for open {{...}}; the operator fills those
//              in the repo themselves, they do not come from --values.
// --fill-assets additionally writes the values directly into assets/legal/**.json.
//
// While placeholders are open, the page sets "noindex".
import 'dart:convert';
import 'dart:io';

/// Known provider keys for `requires`.
const Set<String> telemetryProviders = <String>{'umami', 'sentry', 'firebase'};

/// Further providers with their own consent that do not fall under
/// `telemetry`: `ga4` = reach measurement with Google (GTM/GA4, web only),
/// `trustpilot` = profile link (config/trustpilot.yaml), `trustpilot-widget` =
/// additionally the consent-gated TrustBox in the web version.
const Set<String> knownProviders = <String>{
  ...telemetryProviders,
  'ga4',
  'trustpilot',
  'trustpilot-widget',
};

/// Loose placeholder pattern, character for character identical to
/// `PLACEHOLDER_PATTERN` in tool/legal_store_check.py (a test compares
/// both). Besides `{{NAME}}` it also recognizes `{{ NAME }}`, `{{A-B}}`, umlauts and
/// full-width braces (U+FF5B/U+FF5D), so that no mistyped entry
/// slips through the check. Group 1 is the name (before trimming).
const String placeholderPattern =
    r'[{\uFF5B][ \t\u00A0\u3000]*[{\uFF5B][ \t\u00A0\u3000]*'
    r'([^{}\uFF5B\uFF5D\r\n]{1,80}?)'
    r'[ \t\u00A0\u3000]*[}\uFF5D][ \t\u00A0\u3000]*[}\uFF5D]';

final RegExp _placeholder = RegExp(placeholderPattern);

/// Name of a match without whitespace at the edges.
String _name(Match m) => m.group(1)!.trim();

/// Blank, separator and invisible format characters (Unicode Zs, Cf, whitespace).
final RegExp _invisible = RegExp(r'[\p{Cf}\p{Zs}\s]', unicode: true);

/// Does [value] have visible content (after removing Cf/Zs/whitespace)?
bool hasVisibleContent(String value) =>
    value.replaceAll(_invisible, '').isNotEmpty;

/// Further files that must contain no placeholders with --strict.
const List<String> strictFiles = <String>[
  'SECURITY.md',
  'CODE_OF_CONDUCT.md',
  'docs/ACCESSIBILITY.md',
  'web/.well-known/security.txt',
];

/// Open placeholders per file from [paths] (missing files do not count).
Map<String, Set<String>> openPlaceholdersInFiles(Iterable<String> paths) {
  final Map<String, Set<String>> open = <String, Set<String>>{};
  for (final String path in paths) {
    final File file = File(path);
    if (!file.existsSync()) continue;
    final Set<String> found = findPlaceholders(file.readAsStringSync());
    if (found.isNotEmpty) open[path] = found;
  }
  return open;
}

/// Is a `requires` expression (string or list, "!x" = negation) satisfied?
/// Multiple entries of a list must all hold.
bool requirementMet(Object? requires, Set<String> providers) {
  if (requires == null) return true;
  final List<String> tokens = requires is List
      ? requires.map((Object? e) => '$e').toList()
      : <String>['$requires'];
  for (final String raw in tokens) {
    final bool negate = raw.startsWith('!');
    final String token = negate ? raw.substring(1) : raw;
    final bool active = token == 'telemetry'
        ? providers.any(telemetryProviders.contains)
        : providers.contains(token);
    if (active == negate) return false;
  }
  return true;
}

/// Only values with content: empty values or values consisting only of blank
/// and invisible format characters (Unicode Cf, Zs, e.g. U+200B, U+FEFF,
/// U+00A0) count as unset (the placeholder stays open and
/// marked).
Map<String, String> nonBlankValues(Map<String, String> values) =>
    <String, String>{
      for (final MapEntry<String, String> e in values.entries)
        if (hasVisibleContent(e.value)) e.key: e.value,
    };

/// Values from a decoded JSON object: only non-empty strings count
/// (numbers, null, lists etc. stay open instead of being treated as "null").
Map<String, String> stringValues(Map<String, Object?> decoded) =>
    nonBlankValues(<String, String>{
      for (final MapEntry<String, Object?> e in decoded.entries)
        if (e.value is String) e.key: e.value! as String,
    });

/// Is the placeholder [name] required for the active [providers]?
///
/// [registry] is the content of placeholders.json under "placeholders".
/// Unregistered names are required (so typos stand out).
/// `"required": false` makes an entry optional, unless `"required_if"`
/// (same syntax as `requires`) is met by the active providers.
bool isRequiredPlaceholder(
  String name,
  Map<String, Object?> registry,
  Set<String> providers,
) {
  final Object? info = registry[name];
  if (info is! Map<String, Object?>) return true;
  if (info['required'] != false) return true;
  final Object? cond = info['required_if'];
  return cond != null && requirementMet(cond, providers);
}

/// Open required placeholders (sorted) from [open].
List<String> requiredOpen(
  Set<String> open,
  Map<String, Object?> registry,
  Set<String> providers,
) =>
    open
        .where((String k) => isRequiredPlaceholder(k, registry, providers))
        .toList()
      ..sort();

/// All placeholder names in [text].
Set<String> findPlaceholders(String text) =>
    _placeholder.allMatches(text).map(_name).toSet();

/// Replaces known placeholders; unknown ones are left in place.
String substitute(String text, Map<String, String> values) =>
    text.replaceAllMapped(
      _placeholder,
      (Match m) => values[_name(m)] ?? m.group(0)!,
    );

/// Like [substitute], but for the raw text of a JSON file (values are escaped).
String substituteJsonText(String raw, Map<String, String> values) =>
    raw.replaceAllMapped(_placeholder, (Match m) {
      final String? v = values[_name(m)];
      if (v == null) return m.group(0)!;
      final String encoded = jsonEncode(v);
      return encoded.substring(1, encoded.length - 1);
    });

String escapeHtml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Escapes text, turns "\n" into <br> and marks open placeholders.
String inlineHtml(String text, Map<String, String> values) {
  final StringBuffer out = StringBuffer();
  int last = 0;
  for (final Match m in _placeholder.allMatches(text)) {
    out.write(escapeHtml(text.substring(last, m.start)));
    final String? v = values[_name(m)];
    out.write(
      v != null
          ? escapeHtml(v)
          : '<mark class="ph">${escapeHtml(m.group(0)!)}</mark>',
    );
    last = m.end;
  }
  out.write(escapeHtml(text.substring(last)));
  return out.toString().replaceAll('\n', '<br>');
}

/// Visible blocks of a document (filtered by requires).
List<Map<String, Object?>> visibleBlocks(
  Map<String, Object?> doc,
  Set<String> providers,
) {
  final List<Object?> all = (doc['blocks'] as List<Object?>?) ?? <Object?>[];
  return all
      .whereType<Map<String, Object?>>()
      .where(
        (Map<String, Object?> b) => requirementMet(b['requires'], providers),
      )
      .toList();
}

/// Open placeholders in the visible blocks.
Set<String> openPlaceholders(
  Map<String, Object?> doc,
  Set<String> providers,
  Map<String, String> values,
) {
  final Set<String> open = <String>{};
  for (final Map<String, Object?> b in visibleBlocks(doc, providers)) {
    final List<String> texts = <String>[
      '${b['text'] ?? ''}',
      '${b['address'] ?? ''}',
      '${b['url'] ?? ''}',
      ...((b['items'] as List<Object?>?) ?? <Object?>[]).map(
        (Object? e) => '$e',
      ),
    ];
    for (final String t in texts) {
      open.addAll(
        findPlaceholders(t)
            .where((String k) => (values[k] ?? '').trim().isEmpty),
      );
    }
  }
  return open;
}

const Map<String, Map<String, String>> _ui = <String, Map<String, String>>{
  'de': <String, String>{
    'home': 'Zur App',
    'imprint': 'Impressum',
    'privacy': 'Datenschutz',
    'switchLabel': 'English',
    'switchLang': 'en',
    'license': 'Lizenz',
    'support': 'Support',
    'a11y': 'Barrierefreiheit',
    'siteName': 'LINEFM Radio',
    'descImprint': 'Impressum der LINEFM Radio App.',
    'descPrivacy': 'Datenschutzerklärung der LINEFM Radio App.',
    'updated': 'Stand',
    'nav': 'Rechtliches',
    'locale': 'de_DE',
    'imageAlt': 'LINEFM Radio, {label}. Sechs Sender. Ein Tipp. Jeder Bildschirm. Daneben die Logos der Sender.',
  },
  'en': <String, String>{
    'home': 'Open the app',
    'imprint': 'Imprint',
    'privacy': 'Privacy',
    'switchLabel': 'Deutsch',
    'switchLang': 'de',
    'license': 'License',
    'support': 'Support',
    'a11y': 'Accessibility',
    'siteName': 'LINEFM Radio',
    'descImprint': 'Imprint of the LINEFM Radio app.',
    'descPrivacy': 'Privacy policy of the LINEFM Radio app.',
    'updated': 'As of',
    'nav': 'Legal',
    'locale': 'en_US',
    'imageAlt': 'LINEFM Radio, {label}. Six stations. One tap. Every screen. Next to it the station logos.',
  },
};

/// Legal texts (assets/legal, placeholders, draft marker, noindex while open).
const List<String> legalKinds = <String>['legal-notice', 'privacy'];

/// Information pages without placeholders (tool/pages), indexable.
const List<String> infoKinds = <String>['license', 'support', 'accessibility'];

/// Information pages that still need a legal review: draft marker in the
/// page, placeholders from the operator data, noindex while any is open.
const List<String> draftInfoKinds = <String>['accessibility'];

/// Sitemap with the draft info pages: entries of [draftInfoKinds] are listed
/// only when [indexable] (no open placeholder, same rule as noindex).
String sitemapWithDraftPages(
  String xml,
  String baseUrl,
  String lastmod, {
  required bool indexable,
}) {
  final String base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  String out = xml;
  final StringBuffer add = StringBuffer();
  for (final String kind in draftInfoKinds) {
    out = out.replaceAll(
      RegExp(
        r'  <url>\s*<loc>[^<]*/' + kind + r'/[^<]*</loc>.*?</url>\n',
        dotAll: true,
      ),
      '',
    );
    if (!indexable) continue;
    final String de = '$base${pagePath(kind, 'de')}';
    final String en = '$base${pagePath(kind, 'en')}';
    for (final String loc in <String>[de, en]) {
      add.write(
        '  <url>\n    <loc>$loc</loc>\n    <lastmod>$lastmod</lastmod>\n'
        '    <changefreq>monthly</changefreq>\n    <priority>0.3</priority>\n'
        '    <xhtml:link rel="alternate" hreflang="de" href="$de"/>\n'
        '    <xhtml:link rel="alternate" hreflang="en" href="$en"/>\n'
        '    <xhtml:link rel="alternate" hreflang="x-default" href="$de"/>\n'
        '  </url>\n',
      );
    }
  }
  final int comment = out.indexOf('  <!--');
  final int at = comment >= 0 ? comment : out.lastIndexOf('</urlset>');
  return out.substring(0, at) + add.toString() + out.substring(at);
}

/// Source JSON of a page.
String docPath(String kind, String lang) => legalKinds.contains(kind)
    ? 'assets/legal/$lang/${legalAssetName(kind)}.json'
    : 'tool/pages/$lang/$kind.json';

/// [path] below [root]; the plain [path] for the current folder.
String _in(String root, String path) => root == '.' ? path : '$root/$path';

/// File name (snake_case, without extension) of a legal text. The public
/// web path (`legal-notice`) is stored in the `path` field of the JSON.
String legalAssetName(String kind) => kind.replaceAll('-', '_');

/// Navigation label key in [_ui] per page kind (also the label on the share image).
const Map<String, String> _labelKey = <String, String>{
  'legal-notice': 'imprint',
  'privacy': 'privacy',
  'license': 'license',
  'support': 'support',
  'accessibility': 'a11y',
};

/// Absolute URL of a share image rendered by tool/media/generate.mjs
/// (`type` is `og` or `twitter`, files under web/social/).
String socialImageUrl(String base, String type, String page, String lang) =>
    '$base/social/$type-$page-$lang.png';

/// Open Graph and Twitter card tags for one page. Image sizes match
/// tool/media/social_images.json (Open Graph 1200x630, Twitter 1200x600).
String socialMetaHtml({
  required String kind,
  required String lang,
  required String base,
  required String title,
  required String desc,
  required String selfUrl,
}) {
  final Map<String, String> ui = _ui[lang]!;
  final String other = ui['switchLang']!;
  final String label = ui[_labelKey[kind] ?? ''] ?? title;
  final String alt = escapeHtml(ui['imageAlt']!.replaceAll('{label}', label));
  final String og = escapeHtml(socialImageUrl(base, 'og', kind, lang));
  final String tw = escapeHtml(socialImageUrl(base, 'twitter', kind, lang));
  return '''<meta property="og:type" content="website">
<meta property="og:site_name" content="${ui['siteName']}">
<meta property="og:locale" content="${ui['locale']}">
<meta property="og:locale:alternate" content="${_ui[other]!['locale']}">
<meta property="og:url" content="${escapeHtml(selfUrl)}">
<meta property="og:title" content="${escapeHtml(title)} | ${ui['siteName']}">
<meta property="og:description" content="${escapeHtml(desc)}">
<meta property="og:image" content="$og">
<meta property="og:image:type" content="image/png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="$alt">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${escapeHtml(title)} | ${ui['siteName']}">
<meta name="twitter:description" content="${escapeHtml(desc)}">
<meta name="twitter:image" content="$tw">
<meta name="twitter:image:alt" content="$alt">
''';
}

/// Path of the page: de under /KIND/, en under /KIND/en/.
String pagePath(String kind, String lang) =>
    lang == 'de' ? '/$kind/' : '/$kind/en/';

String _blockHtml(Map<String, Object?> b, Map<String, String> values) {
  final String text = '${b['text'] ?? ''}';
  switch (b['type']) {
    case 'h1':
      return '<h1>${inlineHtml(text, values)}</h1>';
    case 'h2':
      return '<h2>${inlineHtml(text, values)}</h2>';
    case 'p':
      return '<p>${inlineHtml(text, values)}</p>';
    case 'ul':
      final String items = ((b['items'] as List<Object?>?) ?? <Object?>[])
          .map((Object? e) => '<li>${inlineHtml('$e', values)}</li>')
          .join('\n');
      return '<ul>\n$items\n</ul>';
    case 'link':
      final String url = substitute('${b['url'] ?? ''}', values).trim();
      // Only http(s) and mailto become a link (no javascript:, data:, ...);
      // everything else, including an open placeholder, stays text.
      if (!isSafeLinkUrl(url)) return '<p>${inlineHtml(text, values)}</p>';
      return '<p><a href="${escapeHtml(url)}" rel="noopener noreferrer">'
          '${inlineHtml(text, values)}</a></p>';
    case 'mail':
      final String address = substitute('${b['address'] ?? text}', values);
      if (_placeholder.hasMatch(address)) {
        return '<p>${inlineHtml(text, values)}</p>';
      }
      return '<p><a href="mailto:${escapeHtml(address)}">'
          '${inlineHtml(text, values)}</a></p>';
    default:
      throw FormatException('Unknown block type: ${b['type']}');
  }
}

/// Allowed link targets in legal texts: absolute http(s) addresses with a host
/// and mailto.
bool isSafeLinkUrl(String url) {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null) return false;
  final String scheme = uri.scheme.toLowerCase();
  if (scheme == 'mailto') return uri.path.isNotEmpty;
  return (scheme == 'https' || scheme == 'http') && uri.host.isNotEmpty;
}

/// Checks `--base-url`: absolute http(s) address without query and fragment.
String checkedBaseUrl(String raw) {
  final Uri? uri = Uri.tryParse(raw.trim());
  if (uri == null ||
      !(uri.scheme == 'https' || uri.scheme == 'http') ||
      uri.host.isEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw FormatException('--base-url must be an http(s) address: $raw');
  }
  return raw.trim();
}

/// Reads `--providers` and rejects unknown providers (like
/// legal_store_check.py).
Set<String> parseProviders(String raw) {
  final Set<String> providers = raw
      .split(',')
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toSet();
  final Set<String> unknown = providers.difference(knownProviders);
  if (unknown.isNotEmpty) {
    throw FormatException(
      'unknown providers: ${(unknown.toList()..sort()).join(", ")}',
    );
  }
  return providers;
}

/// JSON-LD (schema.org) of an information page. `<` is escaped so the text
/// cannot close the script element.
String jsonLdFor(
  String type,
  String name,
  String description,
  String url,
  String lang,
  String base,
  String siteName,
) => jsonEncode(<String, Object?>{
  '@context': 'https://schema.org',
  '@type': type,
  'name': name,
  'description': description,
  'url': url,
  'inLanguage': lang,
  'isPartOf': <String, Object?>{
    '@type': 'WebSite',
    'name': siteName,
    'url': '$base/',
  },
}).replaceAll('<', r'\u003c');

/// Renders a complete HTML page.
String renderPage(
  Map<String, Object?> doc, {
  required String kind,
  required String lang,
  required String baseUrl,
  required Set<String> providers,
  required Map<String, String> values,
}) {
  final Map<String, String> ui = _ui[lang]!;
  final String other = ui['switchLang']!;
  final String base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final String selfUrl = '$base${pagePath(kind, lang)}';
  final String deUrl = '$base${pagePath(kind, 'de')}';
  final String enUrl = '$base${pagePath(kind, 'en')}';
  final String switchUrl = other == 'de' ? deUrl : enUrl;
  final String css = lang == 'de' ? 'legal.css' : '../legal.css';
  // Without an icon link browsers request /favicon.ico, which does not exist.
  final String icon = lang == 'de' ? '../favicon.png' : '../../favicon.png';
  final bool isDraft = openPlaceholders(doc, providers, values).isNotEmpty;
  final String title = '${doc['title']}';
  final String desc =
      doc['description'] as String? ??
      ui[kind == 'legal-notice' ? 'descImprint' : 'descPrivacy']!;
  final bool isLegal = legalKinds.contains(kind);
  final Object? schemaType = doc['schemaType'];
  final String jsonLd = schemaType is String
      ? '<script type="application/ld+json">'
            '${jsonLdFor(schemaType, title, desc, selfUrl, lang, base, ui['siteName']!)}'
            '</script>\n'
      : '';
  final String body = visibleBlocks(
    doc,
    providers,
  ).map((Map<String, Object?> b) => _blockHtml(b, values)).join('\n');
  final String updated = '${doc['updated'] ?? ''}';

  return '''<!doctype html>
<html lang="$lang">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHtml(title)} | ${ui['siteName']}</title>
<meta name="description" content="${escapeHtml(desc)}">
<meta name="robots" content="${isDraft ? 'noindex, nofollow' : 'index, follow'}">
<meta name="theme-color" content="#0f1221">
<meta name="color-scheme" content="dark light">
<link rel="canonical" href="${escapeHtml(selfUrl)}">
<link rel="alternate" hreflang="de" href="${escapeHtml(deUrl)}">
<link rel="alternate" hreflang="en" href="${escapeHtml(enUrl)}">
<link rel="alternate" hreflang="x-default" href="${escapeHtml(deUrl)}">
<link rel="stylesheet" href="$css">
<link rel="icon" type="image/png" sizes="48x48" href="$icon">
${socialMetaHtml(kind: kind, lang: lang, base: base, title: title, desc: desc, selfUrl: selfUrl)}$jsonLd</head>
<body>
${isLegal || draftInfoKinds.contains(kind) ? '<!-- ENTWURF: Rechtstext muss vor Veroeffentlichung anwaltlich geprueft werden. -->\n' : ''}<header class="site-header">
<a class="brand" href="${escapeHtml(base)}/">${ui['siteName']}</a>
<nav aria-label="${ui['nav']}">
<a href="${pagePath('legal-notice', lang)}"${kind == 'legal-notice' ? ' aria-current="page"' : ''}>${ui['imprint']}</a>
<a href="${pagePath('privacy', lang)}"${kind == 'privacy' ? ' aria-current="page"' : ''}>${ui['privacy']}</a>
<a href="${pagePath('license', lang)}"${kind == 'license' ? ' aria-current="page"' : ''}>${ui['license']}</a>
<a href="${pagePath('support', lang)}"${kind == 'support' ? ' aria-current="page"' : ''}>${ui['support']}</a>
<a href="${pagePath('accessibility', lang)}"${kind == 'accessibility' ? ' aria-current="page"' : ''}>${ui['a11y']}</a>
<a href="${escapeHtml(switchUrl)}" hreflang="$other" lang="$other">${ui['switchLabel']}</a>
</nav>
</header>
<main>
$body
<p class="meta">${ui['updated']}: ${escapeHtml(updated)}</p>
<p><a href="${escapeHtml(base)}/">${ui['home']}</a></p>
</main>
</body>
</html>
''';
}

/// Shared stylesheet (dark like the app, light when the system setting says so).
const String legalCss =
    '''/* Erzeugt von tool/gen_legal_html.dart, nicht von Hand aendern. */
:root {
  color-scheme: dark light;
  --bg: #0f1221;
  --text: #ffffff;
  --muted: #a4a7b6;
  --line: rgba(255, 255, 255, 0.12);
  --link: #ffffff;
  --mark: #ff7a93;
}
@media (prefers-color-scheme: light) {
  :root {
    --bg: #f4f5fa;
    --text: #0f1221;
    --muted: #4a4e62;
    --line: rgba(15, 18, 33, 0.14);
    --link: #0f1221;
    --mark: #9b0025;
  }
}
* { box-sizing: border-box; }
body {
  margin: 0;
  background: var(--bg);
  color: var(--text);
  font: 16px/1.65 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}
.site-header, main { max-width: 46rem; margin: 0 auto; padding: 0 16px; }
.site-header {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 24px;
  align-items: center;
  justify-content: space-between;
  padding-top: 20px;
  padding-bottom: 12px;
  border-bottom: 1px solid var(--line);
}
.brand { font-weight: 700; letter-spacing: 0.12em; text-transform: uppercase; text-decoration: none; }
.site-header nav { display: flex; flex-wrap: wrap; gap: 4px 20px; }
a { color: var(--link); text-underline-offset: 3px; }
a:focus-visible { outline: 2px solid var(--link); outline-offset: 3px; }
a[aria-current="page"] { font-weight: 700; }
main { padding-top: 24px; padding-bottom: 64px; }
h1 { font-size: 1.9rem; line-height: 1.2; margin: 0 0 16px; }
h2 { font-size: 1.2rem; margin: 32px 0 8px; }
p, ul { margin: 0 0 14px; }
ul { padding-left: 1.3rem; }
.meta { color: var(--muted); margin-top: 32px; }
mark.ph { background: transparent; color: var(--mark); font-weight: 700; }
''';

Map<String, String> _loadValues(String? path) {
  if (path == null) return <String, String>{};
  final Object? decoded = jsonDecode(File(path).readAsStringSync());
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('--values must be a JSON object.');
  }
  return stringValues(decoded);
}

String? _arg(List<String> args, String name) {
  for (final String a in args) {
    if (a.startsWith('--$name=')) return a.substring(name.length + 3);
  }
  return null;
}

Map<String, Object?> _readDoc(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

void _write(String path, String content) {
  final File f = File(path)..createSync(recursive: true);
  f.writeAsStringSync(content);
}

void main(List<String> args) => exitCode = run(args);

/// Generates the pages and returns the exit code. [root] is the project folder
/// (assets/, tool/pages/ and the files of [strictFiles]); [clock] gives the
/// date for the sitemap.
int run(
  List<String> args, {
  String root = '.',
  DateTime Function() clock = DateTime.now,
}) {
  var code = 0;
  final Set<String> providers;
  final String baseUrl;
  try {
    providers = parseProviders(_arg(args, 'providers') ?? '');
    baseUrl = checkedBaseUrl(_arg(args, 'base-url') ?? 'https://app.linefm.de');
  } on FormatException catch (e) {
    stderr.writeln('gen_legal_html: ERROR: ${e.message}');
    return 2;
  }
  final String out = _arg(args, 'out') ?? 'web';
  final Map<String, String> values = nonBlankValues(
    _loadValues(_arg(args, 'values')),
  );
  final bool strict = args.contains('--strict');

  final Object? meta = jsonDecode(
    File(_in(root, 'assets/legal/placeholders.json')).readAsStringSync(),
  );
  final Map<String, Object?> required =
      ((meta! as Map<String, Object?>)['placeholders']!
          as Map<String, Object?>);

  final Set<String> allOpen = <String>{};
  for (final String kind in <String>[...legalKinds, ...infoKinds]) {
    for (final String lang in <String>['de', 'en']) {
      final Map<String, Object?> doc = _readDoc(_in(root, docPath(kind, lang)));
      if (legalKinds.contains(kind) && doc['path'] != kind) {
        stderr.writeln(
          'gen_legal_html: ERROR: ${docPath(kind, lang)} must carry "path": "$kind".',
        );
        return 2;
      }
      allOpen.addAll(openPlaceholders(doc, providers, values));
      final String dir = lang == 'de' ? '$out/$kind' : '$out/$kind/en';
      _write(
        '$dir/index.html',
        renderPage(
          doc,
          kind: kind,
          lang: lang,
          baseUrl: baseUrl,
          providers: providers,
          values: values,
        ),
      );
    }
    _write('$out/$kind/legal.css', legalCss);
  }

  if (args.contains('--fill-assets')) {
    for (final String lang in <String>['de', 'en']) {
      for (final String kind in <String>['legal-notice', 'privacy']) {
        final File f = File(_in(root, docPath(kind, lang)));
        f.writeAsStringSync(substituteJsonText(f.readAsStringSync(), values));
      }
    }
  }

  final File sitemap = File('$out/sitemap.xml');
  if (sitemap.existsSync()) {
    final bool indexable = <String>[
      for (final String k in draftInfoKinds)
        for (final String l in <String>['de', 'en'])
          ...openPlaceholders(
            _readDoc(_in(root, docPath(k, l))),
            providers,
            values,
          ),
    ].isEmpty;
    final String xml = sitemap.readAsStringSync();
    final String updated = sitemapWithDraftPages(
      xml,
      baseUrl,
      clock().toIso8601String().substring(0, 10),
      indexable: indexable,
    );
    if (updated != xml) sitemap.writeAsStringSync(updated);
  }

  final List<String> openRequired = requiredOpen(allOpen, required, providers);
  stdout.writeln(
    'Pages written to $out/ (providers: ${providers.isEmpty ? "none" : providers.join(", ")}).',
  );
  if (allOpen.isNotEmpty) {
    stdout.writeln(
      'Open placeholders (${allOpen.length}): ${(allOpen.toList()..sort()).join(", ")}',
    );
    stdout.writeln('Pages carry noindex until all placeholders are filled.');
  }
  if (strict && openRequired.isNotEmpty) {
    stderr.writeln(
      'gen_legal_html: ERROR (--strict): required entries missing: ${openRequired.join(", ")}',
    );
    code = 1;
  }
  if (strict) {
    final Map<String, Set<String>> files = openPlaceholdersInFiles(
      strictFiles.map((String f) => _in(root, f)),
    );
    for (final MapEntry<String, Set<String>> e in files.entries) {
      stderr.writeln(
        'gen_legal_html: ERROR (--strict): ${e.key} still contains placeholders: '
        '${(e.value.toList()..sort()).join(", ")}',
      );
      code = 1;
    }
  }
  return code;
}
