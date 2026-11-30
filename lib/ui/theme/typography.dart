import 'dart:math' as math;

import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Font families (bundled locally, spec 4.5).
abstract final class LinefmFonts {
  /// Body text, weights 400 and 600.
  static const String body = 'Poppins';

  /// Brand, station names, navigation (weight 700).
  static const String brand = 'Syncopate';
}

/// Text styles of the web app (spec 4.5). Colors come from the theme, not from
/// the styles; callers set them via `copyWith(color: ...)`.
abstract final class LinefmText {
  static const TextStyle _brand = TextStyle(
    fontFamily: LinefmFonts.brand,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
  static const TextStyle _body = TextStyle(
    fontFamily: LinefmFonts.body,
    fontWeight: FontWeight.w400,
  );

  /// "LINEFM" wordmark in the header (2rem).
  static const TextStyle brandHeader = TextStyle(
    fontFamily: LinefmFonts.brand,
    fontWeight: FontWeight.w700,
    fontSize: LinefmType.display,
    height: 1.2,
  );

  /// Loading screen (2rem, 2.3rem from 480 px).
  static TextStyle loaderBrand({bool compact = false}) => brandHeader.copyWith(
    fontSize: compact ? LinefmType.hero : LinefmType.display,
  );

  /// Section heading (h1 of the web app, 25 px, uppercase).
  static final TextStyle sectionHeading = _brand.copyWith(
    fontSize: LinefmType.heading,
    height: 1.4,
  );

  // Lower bound of 12 sp for all text; the web app used
  // 9 to 11 px.

  /// Station name in list and grid (12).
  static TextStyle stationName({bool grid = false}) =>
      _brand.copyWith(fontSize: LinefmType.caption, height: 1.3);

  /// Ticker "Artist - Title" (12).
  static final TextStyle ticker = _body.copyWith(
    fontSize: LinefmType.caption,
    height: 1.4,
  );

  /// Large brand number in the player style, `clamp(20, 7vw, 32)` of the width
  /// (alarm time).
  static TextStyle playerTitle(double viewportWidth) => _brand.copyWith(
    fontSize: math.min(
      LinefmType.display,
      math.max(LinefmType.title, viewportWidth * 0.07),
    ),
    height: 1.25,
  );

  /// Song title in the player: Syncopate has no small caps, so mixed case
  /// renders as "LIonHeart". Callers therefore set the text in uppercase
  /// (`toUpperCase()`), like station names and headings.
  /// 20, 25 from 600 dp (scale `LinefmType`).
  static TextStyle playerSongTitle(double viewportWidth) => _brand.copyWith(
    fontSize: viewportWidth >= 600 ? LinefmType.heading : LinefmType.title,
    height: 1.3,
  );

  /// Dialog titles (Poppins SemiBold 20). Syncopate has no lower case, so a
  /// mixed-case title such as "Clear storage?" rendered as "cLear storage?";
  /// dialog titles are sentences and stay in the body family.
  static final TextStyle dialogTitle = _body.copyWith(
    fontWeight: FontWeight.w600,
    fontSize: LinefmType.title,
    height: 1.3,
  );

  /// Artist in the player (16).
  static final TextStyle playerArtist = _body.copyWith(
    fontSize: LinefmType.bodyLarge,
    height: 1.4,
  );

  /// Poppins SemiBold for titles in lists (real 600, no synthetic
  /// bolding as in the web app).
  static final TextStyle listTitleStrong = _body.copyWith(
    fontWeight: FontWeight.w600,
    fontSize: LinefmType.body,
    height: 1.4,
  );

  /// List row (14).
  static final TextStyle listTitle = _body.copyWith(
    fontSize: LinefmType.body,
    height: 1.4,
  );

  /// List secondary line (12).
  static final TextStyle listMeta = _body.copyWith(
    fontSize: LinefmType.caption,
    height: 1.4,
  );

  /// Time in the history (9 in the web app, raised to 12).
  static final TextStyle time = _body.copyWith(
    fontSize: LinefmType.caption,
    height: 1.2,
  );

  /// Settings title (14, SemiBold).
  static final TextStyle settingTitle = _body.copyWith(
    fontWeight: FontWeight.w600,
    fontSize: LinefmType.body,
    height: 1.4,
  );

  /// Settings description (12, line height 1.5).
  static final TextStyle settingCopy = _body.copyWith(
    fontSize: LinefmType.caption,
    height: 1.5,
  );

  /// Navigation (web app 10 px, spec 9; raised to 12) with
  /// 0.06 em letter spacing so "VERLAUF"/"STATIONS" also fit at 320 dp.
  /// Line height 1.3 like the other Syncopate lines, so the label
  /// does not depend on the font metrics.
  static final TextStyle nav = _brand.copyWith(
    fontSize: LinefmType.caption,
    height: 1.3,
    letterSpacing: LinefmType.caption * 0.06,
  );

  /// Mini player title (16, phone 14).
  static TextStyle miniTitle({bool compact = false}) => _body.copyWith(
    fontWeight: FontWeight.w600,
    fontSize: compact ? LinefmType.body : LinefmType.bodyLarge,
    height: 1.3,
  );

  /// Mini player artist (14, phone 11 -> 12 for legibility).
  static TextStyle miniArtist({bool compact = false}) => _body.copyWith(
    fontSize: compact ? LinefmType.caption : LinefmType.body,
    height: 1.3,
  );

  /// Notice texts (storage notice, 12).
  static final TextStyle notice = _body.copyWith(
    fontSize: LinefmType.caption,
    height: 1.5,
  );

  /// Full Material text scale on Poppins/Syncopate.
  static TextTheme textTheme(Color text) {
    TextStyle b(
      double size, {
      FontWeight w = FontWeight.w400,
      double h = 1.4,
    }) => TextStyle(
      fontFamily: LinefmFonts.body,
      fontSize: size,
      fontWeight: w,
      height: h,
      color: text,
    );
    TextStyle d(double size) => TextStyle(
      fontFamily: LinefmFonts.brand,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: text,
    );
    return TextTheme(
      displayLarge: d(LinefmType.display),
      displayMedium: d(LinefmType.heading),
      displaySmall: d(LinefmType.heading),
      headlineLarge: d(LinefmType.heading),
      headlineMedium: d(LinefmType.title),
      headlineSmall: d(LinefmType.bodyLarge),
      titleLarge: b(LinefmType.title, w: FontWeight.w600),
      titleMedium: b(LinefmType.bodyLarge, w: FontWeight.w600),
      titleSmall: b(LinefmType.body, w: FontWeight.w600),
      bodyLarge: b(LinefmType.bodyLarge),
      bodyMedium: b(LinefmType.body),
      bodySmall: b(LinefmType.caption, h: 1.5),
      labelLarge: b(LinefmType.body, w: FontWeight.w600),
      labelMedium: b(LinefmType.caption, w: FontWeight.w600),
      labelSmall: b(LinefmType.caption),
    );
  }
}
