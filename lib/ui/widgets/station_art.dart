import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/station_style.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Abbreviation of a station as in the web app: name without "LineFM" and "+",
/// first three characters, uppercase ("LineFM +MAIN" becomes "MAI", "FobFM"
/// "FOB").
String stationInitials(String displayName) {
  final stripped = displayName.replaceFirst(
    RegExp(r'^LineFM\s*\+?', caseSensitive: false),
    '',
  );
  final source = stripped.isEmpty ? displayName : stripped;
  final end = source.length < 3 ? source.length : 3;
  return source.substring(0, end).toUpperCase();
}

/// Station logo on a station-color gradient. Until the logo has loaded (or if
/// it is missing) the abbreviation is shown; the logo fades in over 200 ms.
///
/// Bundled stations use the logo from the app package. Stations loaded later
/// without a bundled logo load it from their logo address (allowed hosts
/// only, see stations_config.dart); until then and on errors the placeholder
/// in the station color stays, the same in both themes as for bundled
/// stations.
///
/// The logo is purely decorative (the name sits next to it), so it has no
/// semantics.
class StationArt extends StatelessWidget {
  const StationArt({
    super.key,
    required this.station,
    this.size = 72,
    this.borderRadius = LinefmMetrics.radiusLogo,
  });

  final Station station;
  final double size;

  /// Corner radius, default [LinefmMetrics.radiusLogo].
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    // Abbreviation size 11 at 48 dp, growing linearly.
    final fontSize = size * 11 / 48;
    final onColor = StationStyle.onStation(station.color, large: true);
    final cachePx = (size * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(1, 1024);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: StationStyle.artGradient(station.color),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Center(
                  child: Opacity(
                    opacity: 0.8,
                    child: Text(
                      stationInitials(station.displayName),
                      style: TextStyle(
                        fontFamily: LinefmFonts.brand,
                        fontWeight: FontWeight.w700,
                        fontSize: fontSize,
                        color: onColor,
                      ),
                    ),
                  ),
                ),
                ?_logo(station, cachePx),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Logo image or null (then only the placeholder remains).
  static Widget? _logo(Station station, int cachePx) {
    Widget fade(BuildContext context, Widget child, int? frame, bool sync) =>
        sync
        ? child
        : AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: LinefmMetrics.fast,
            child: child,
          );
    Widget hide(BuildContext context, Object error, StackTrace? stack) =>
        const SizedBox.shrink();
    final asset = station.logoAsset;
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        // Decode at display size only: the logos are large, 48 dp is
        // enough in list and ticker.
        cacheWidth: cachePx,
        excludeFromSemantics: true,
        frameBuilder: fade,
        errorBuilder: hide,
      );
    }
    if (station.logoUrl.isEmpty) return null;
    return Image.network(
      station.logoUrl,
      fit: BoxFit.cover,
      cacheWidth: cachePx,
      excludeFromSemantics: true,
      frameBuilder: fade,
      errorBuilder: hide,
    );
  }
}
