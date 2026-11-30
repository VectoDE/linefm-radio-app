import 'dart:ui' show Color;

import 'package:linefm_radio/ui/theme/tokens.dart';

/// WCAG 2.x contrast calculation (relative luminance, ratio 1:1 to 21:1).
abstract final class Contrast {
  /// Minimum contrast for normal text (AA).
  static const double aaText = 4.5;

  /// Minimum contrast for large text and controls/icons (AA).
  static const double aaLarge = 3.0;

  /// Enhanced contrast for normal text (AAA).
  static const double aaaText = 7.0;

  /// Dark foreground on light station colors (identical to `background`).
  static const Color ink = LinefmPalette.ink;

  /// Light foreground on dark station colors.
  static const Color paper = LinefmPalette.paper;

  /// Contrast ratio of two opaque colors.
  static double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// Contrast of [fg] on [bg]; a semi-transparent [fg] is blended onto [bg]
  /// first.
  static double ratioOver(Color fg, Color bg) =>
      ratio(Color.alphaBlend(fg, bg), bg);

  /// Foreground on [background]: [paper] as long as it reaches the minimum
  /// contrast (AA: 4.5:1, 3:1 for [large]), otherwise the higher-contrast of
  /// [paper] and [ink]. This keeps the web look (white text) where it is
  /// legible; FobFM (1.26:1) and +GAMING (2.38:1) get dark text.
  static Color onColor(Color background, {bool large = false}) {
    final paperRatio = ratio(paper, background);
    if (paperRatio >= (large ? aaLarge : aaText)) return paper;
    return paperRatio >= ratio(ink, background) ? paper : ink;
  }
}
