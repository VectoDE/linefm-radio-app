import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final brightness in Brightness.values) {
    final theme = buildLinefmTheme(brightness);
    final tokens = theme.extension<LinefmColors>()!;

    test('$brightness: navigation bar colours follow the selection', () {
      final label = theme.navigationBarTheme.labelTextStyle!;
      expect(
        label.resolve(<WidgetState>{WidgetState.selected})!.color,
        tokens.accent,
      );
      expect(label.resolve(<WidgetState>{})!.color, tokens.muted);
      final icon = theme.navigationBarTheme.iconTheme!;
      expect(
        icon.resolve(<WidgetState>{WidgetState.selected})!.color,
        tokens.accent,
      );
      expect(icon.resolve(<WidgetState>{})!.color, tokens.muted);
    });

    test('$brightness: outlined button border reacts to hover and focus', () {
      final side = theme.outlinedButtonTheme.style!.side!;
      expect(side.resolve(<WidgetState>{})!.color, tokens.line);
      expect(
        side.resolve(<WidgetState>{WidgetState.hovered})!.color,
        tokens.text.withValues(alpha: 0.35),
      );
      expect(
        side.resolve(<WidgetState>{WidgetState.focused})!.width,
        greaterThan(1),
      );
    });

    test('$brightness: colours copy and interpolate', () {
      expect(tokens.copyWith().text, tokens.text);
      final other = LinefmColors.dark == tokens
          ? LinefmColors.light
          : LinefmColors.dark;
      final copy = tokens.copyWith(
        background: other.background,
        surface: other.surface,
        surfaceRaised: other.surfaceRaised,
        text: other.text,
        muted: other.muted,
        line: other.line,
        accent: other.accent,
        heart: other.heart,
        switchTrackOff: other.switchTrackOff,
        miniPlayerBg: other.miniPlayerBg,
        navBg: other.navBg,
        tickerText: other.tickerText,
        switchTrackOn: other.switchTrackOn,
        popoverBg: other.popoverBg,
        coverShadow: other.coverShadow,
        onAccent: other.onAccent,
        headerShadow: other.headerShadow,
        noticeShadow: other.noticeShadow,
      );
      expect(copy.background, other.background);
      expect(copy.noticeShadow, other.noticeShadow);
      expect(tokens.lerp(null, 0.5), tokens);
      expect(tokens.lerp(other, 1).text, other.text);
    });
  }
}
