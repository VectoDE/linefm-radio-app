/// Which links the app may hand to the operating system.
///
/// Only `https` URLs to an explicit host list and `mailto:` addresses are
/// allowed. Everything else (other schemes, `http`, unknown hosts, URLs with
/// user info) is refused, so a tampered cache entry or upstream response
/// cannot make the app open an arbitrary target.
library;

/// Hosts that are allowed together with all of their subdomains.
const Set<String> externalDomainAllowlist = <String>{
  'linefm.de',
  'laut.fm',
  'radiogruppe.de',
};

/// Hosts that are allowed exactly (no subdomains).
const Set<String> externalHostAllowlist = <String>{
  // Source code and developer profile.
  'github.com',
  // Music services (Apple Music via iTunes trackViewUrl, search links).
  'music.apple.com',
  'geo.music.apple.com',
  'itunes.apple.com',
  'open.spotify.com',
  'music.youtube.com',
  // Store pages.
  'apps.apple.com',
  'play.google.com',
  'flathub.org',
  'apps.microsoft.com',
  // Trust badges.
  'gridinsoft.com',
  'www.trustpilot.com',
  'de.trustpilot.com',
  // Linked from the privacy policy.
  'policies.google.com',
  'support.google.com',
  'corporate.trustpilot.com',
  'www.dataprivacyframework.gov',
};

/// Hosts a `trackViewUrl` from the iTunes Search API may point to.
const Set<String> appleMusicHosts = <String>{
  'music.apple.com',
  'geo.music.apple.com',
  'itunes.apple.com',
};

bool _hostAllowed(String host, Set<String> extraHosts) {
  final h = host.toLowerCase();
  if (externalHostAllowlist.contains(h) || extraHosts.contains(h)) {
    return true;
  }
  for (final domain in externalDomainAllowlist) {
    if (h == domain || h.endsWith('.$domain')) return true;
  }
  return false;
}

/// Is [uri] a plain `https` URL without user info, port tricks or empty
/// host?
bool isPlainHttps(Uri uri) =>
    uri.isScheme('https') &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty &&
    (!uri.hasPort || uri.port == 443);

/// May [uri] be opened outside the app? [extraHosts] adds hosts from the
/// build configuration (web base URL, trust badge links).
bool isAllowedExternalUri(Uri uri, {Set<String> extraHosts = const {}}) {
  if (uri.isScheme('mailto')) {
    return uri.path.contains('@') && !uri.path.contains('\n');
  }
  return isPlainHttps(uri) && _hostAllowed(uri.host, extraHosts);
}

/// Hosts of the configured [urls] that are valid plain `https` URLs.
Set<String> hostsOf(Iterable<String> urls) => <String>{
  for (final url in urls)
    if (Uri.tryParse(url) case final uri? when isPlainHttps(uri))
      uri.host.toLowerCase(),
};

/// [url] if it is an `https` Apple Music link, otherwise `null`.
String? appleMusicUrlOrNull(Object? url) {
  if (url is! String) return null;
  final uri = Uri.tryParse(url);
  if (uri == null || !isPlainHttps(uri)) return null;
  return appleMusicHosts.contains(uri.host.toLowerCase()) ? url : null;
}
