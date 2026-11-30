import 'package:linefm_radio/ui/theme/contrast.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Gradients and foreground colors derived from the station color
/// (Web: `color-mix(in srgb, var(--station-color) N%, ...)`).
abstract final class StationStyle {
  /// Dark ink of the web app for gradients in dark mode.
  static const Color _ink = Contrast.ink;

  /// Mixes [color] with share [amount] (0 to 1) into [base], like
  /// `color-mix(in srgb, color amount, base)`.
  static Color mix(Color color, double amount, Color base) =>
      Color.alphaBlend(color.withValues(alpha: amount), base);

  /// Gradient of the station card: 285 degrees, 20 % station color in `surface`
  /// to `surface` at 61 %.
  static LinearGradient cardGradient(Color color, LinefmColors c) =>
      LinearGradient(
        begin: const Alignment(0.966, 0.259),
        end: const Alignment(-0.966, -0.259),
        colors: <Color>[mix(color, 0.20, c.surface), c.surface],
        stops: const <double>[0, 0.61],
      );

  /// Gradient behind the station logo (145 degrees, station color to `#171929`).
  static LinearGradient artGradient(Color color) => LinearGradient(
    begin: const Alignment(-0.574, -0.819),
    end: const Alignment(0.574, 0.819),
    colors: <Color>[color, LinefmPalette.artGradientEnd],
  );

  /// Background of the player screen. Dark like the web app (84 % -> 38 % at
  /// 38 % -> `#0f1221` at 88 %), light with softer shares in `background`.
  static LinearGradient playerGradient(
    Color color,
    LinefmColors c,
    Brightness brightness,
  ) {
    final dark = brightness == Brightness.dark;
    final base = dark ? _ink : c.background;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        mix(color, dark ? 0.84 : 0.62, base),
        mix(color, dark ? 0.38 : 0.26, base),
        base,
      ],
      stops: const <double>[0, 0.38, 0.88],
    );
  }

  /// Foreground for elements at the top edge of the player gradient (header).
  static Color onPlayerTop(
    Color color,
    LinefmColors c,
    Brightness brightness,
  ) => Contrast.onColor(playerGradient(color, c, brightness).colors.first);

  /// Foreground for titles and buttons in the middle of the gradient.
  static Color onPlayerBody(
    Color color,
    LinefmColors c,
    Brightness brightness,
  ) => Contrast.onColor(playerGradient(color, c, brightness).colors[1]);

  /// Foreground for text directly on the full station color (abbreviations,
  /// badges). See the table in `tokens.dart`.
  static Color onStation(Color color, {bool large = false}) =>
      Contrast.onColor(color, large: large);

  /// Accent of the station card (border active/hover). If the border does not
  /// reach 3:1 against the background (WCAG 1.4.11), the station color is
  /// shifted toward contrast: lightened in dark mode (e.g. +MAIN `#4B4B7D`,
  /// 2.3:1), darkened in light mode (e.g. FobFM cyan on white).
  static Color border(Color color, LinefmColors c) {
    if (Contrast.ratio(color, c.background) >= Contrast.aaLarge) return color;
    final lighten = c.background.computeLuminance() < 0.5;
    final target = lighten ? LinefmPalette.paper : LinefmPalette.black;
    var t = color;
    for (var i = 1; i <= 16; i++) {
      t = mix(target, i * 0.04, color);
      if (Contrast.ratio(t, c.background) >= Contrast.aaLarge) return t;
    }
    return t;
  }
}
