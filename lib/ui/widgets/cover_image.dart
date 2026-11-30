import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:linefm_radio/data/artwork/cached_cover_image.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/widgets/station_art.dart';
import 'package:material_ui/material_ui.dart';

/// Cover with a fallback chain: cover URL, then station logo, then
/// abbreviation (`StationArt`). While loading and on errors the fallback stays
/// visible, the cover fades in over it in 250 ms. When [url] changes, it
/// cross-fades without flicker (`gaplessPlayback`).
///
/// Web: `WebHtmlElementStrategy.fallback` loads images without CORS approval
/// (iTunes CDN) through an HTML element instead of failing with a blank area.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.station,
    this.url,
    this.size = 72,
    this.borderRadius,
    this.shadow = false,
    this.semanticLabel,
  });

  /// On-device cover cache (native platforms), set once at start-up.
  /// Null (web, tests, folder unavailable): plain network image, cached by
  /// the browser or only in memory.
  static CoverDiskCache? diskCache;

  final Station station;

  /// Cover URL (iTunes 600x600) or null.
  final String? url;
  final double size;

  /// Default: [LinefmMetrics.radiusLogo]. Player: 24 (phone 16).
  final double? borderRadius;

  /// Cover shadow as in the player (spec 4.4).
  final bool shadow;

  /// Description for screen readers. Null = decorative.
  final String? semanticLabel;

  /// Image provider for [url]: on-device cache first on native platforms.
  /// Also used by the blurred mini player backdrop.
  static ImageProvider<Object> providerFor(String url) {
    final disk = diskCache;
    if (kIsWeb || disk == null) {
      return NetworkImage(
        url,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      );
    }
    return CachedCoverImage(url, cache: disk);
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      borderRadius ?? LinefmMetrics.radiusLogo,
    );
    final colors = Theme.of(context).extension<LinefmColors>()!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheSize = (size * dpr).round();
    final cover = url;

    Widget child = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        StationArt(station: station, size: size, borderRadius: 0),
        if (cover != null && cover.isNotEmpty)
          Image(
            image: ResizeImage.resizeIfNeeded(
              cacheSize,
              null,
              providerFor(cover),
            ),
            key: ValueKey<String>(cover),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, sync) => sync
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: LinefmMetrics.medium,
                    curve: Curves.easeOut,
                    child: child,
                  ),
            errorBuilder: (context, error, stack) => const SizedBox.shrink(),
          ),
      ],
    );

    child = ClipRRect(borderRadius: radius, child: child);

    if (shadow) {
      child = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: LinefmMetrics.coverShadows(colors, dark: dark),
        ),
        child: child,
      );
    }

    return Semantics(
      image: semanticLabel != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(dimension: size, child: child),
    );
  }
}
