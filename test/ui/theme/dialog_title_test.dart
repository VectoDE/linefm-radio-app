import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final brightness in Brightness.values) {
    test('$brightness: dialog titles use the body family, not Syncopate', () {
      final theme = buildLinefmTheme(brightness);
      final style = theme.dialogTheme.titleTextStyle!;
      // Syncopate has no lower case; mixed-case titles must not use it.
      expect(style.fontFamily, LinefmFonts.body);
      expect(style.fontWeight, FontWeight.w600);
    });

    test('$brightness: time input fields look editable, one title style', () {
      final theme = buildLinefmTheme(brightness);
      final picker = theme.timePickerTheme;
      expect(picker.helpTextStyle, theme.dialogTheme.titleTextStyle);
      final shape = picker.hourMinuteShape! as RoundedRectangleBorder;
      expect(shape.side.style, BorderStyle.solid);
      expect(picker.inputDecorationTheme!.enabledBorder, isNotNull);
    });
  }
}
