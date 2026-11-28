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

  /// One content width for every page (stations, history, favorites,
  /// settings, about). Content starts at the header's left inset and stops
  /// here; on wide windows the space to the right stays empty, so headings
  /// line up with the word mark instead of floating in a centred column.
  static const double maxContentWidth = 1040;

  /// Line length for running text (legal pages), inside the same grid.
  static const double readingWidth = 720;

  /// Page margin for the current window class.
  static double gutter(BuildContext context) =>
      WindowClass.of(context) == WindowClass.expanded ? expanded : compact;

  /// Horizontal padding for a content area [width] wide: the page margin on
  /// the left (aligned with the header), and on the right whatever keeps the
  /// content at most [maxWidth] wide.
  static EdgeInsets horizontal(
    BuildContext context,
    double width, {
    double maxWidth = maxContentWidth,
  }) {
    final base = gutter(context);
    final rest = width - base - maxWidth;
    return EdgeInsets.only(left: base, right: rest > base ? rest : base);
  }
}
