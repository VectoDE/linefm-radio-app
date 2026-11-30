import 'package:linefm_radio/domain/station.dart';

/// Links to stations: web address for sharing and app link (deep link).
class ShareLinks {
  const ShareLinks._();

  /// `https://app.linefm.de/?station={slug}` (base without a trailing slash).
  static String stationUrl(String webBaseUrl, Station station) {
    final base = webBaseUrl.endsWith('/')
        ? webBaseUrl.substring(0, webBaseUrl.length - 1)
        : webBaseUrl;
    return '$base/?station=${station.slug}';
  }

  /// `linefm://play?station={slug}` (opens the installed app).
  static Uri stationAppLink(Station station) => Uri(
    scheme: 'linefm',
    host: 'play',
    queryParameters: <String, String>{'station': station.slug},
  );
}
