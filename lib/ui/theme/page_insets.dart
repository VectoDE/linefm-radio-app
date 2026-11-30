import 'package:linefm_radio/ui/theme/breakpoints.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One horizontal page margin for the header and every screen, so the
/// wordmark, headings and content share the same left edge.
abstract final class PageInsets {
  /// Margin on compact and medium windows.
  static const double compact = LinefmSpace.gutter;

  /// Margin on expanded windows (rail layout).
  static const double expanded = LinefmSpace.xl;

  /// Line length for running text (legal pages), inside the same grid.
  static const double readingWidth = 720;

  /// Page margin for the current window class.
  static double gutter(BuildContext context) =>
      WindowClass.of(context) == WindowClass.expanded ? expanded : compact;

  /// Horizontal padding for a content area [width] wide.
  ///
  /// Without [maxWidth] the content spans the full width with the page
  /// margin on both sides, so lists sit evenly between the edges on wide
  /// windows and the left edge stays aligned with the header. With
  /// [maxWidth] (running text) the left margin stays and the right one grows
  /// so the content is at most [maxWidth] wide.
  static EdgeInsets horizontal(
    BuildContext context,
    double width, {
    double? maxWidth,
  }) {
    final base = gutter(context);
    if (maxWidth == null) return EdgeInsets.symmetric(horizontal: base);
    final rest = width - base - maxWidth;
    return EdgeInsets.only(left: base, right: rest > base ? rest : base);
  }
}
