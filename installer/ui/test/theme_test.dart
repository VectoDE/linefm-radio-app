import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const a = SetupColors.dark;
  const b = SetupColors.light;
  const probe = Color(0xFF123456);

  List<Color> fields(SetupColors c) => [
    c.background,
    c.surface,
    c.surfaceRaised,
    c.text,
    c.muted,
    c.line,
    c.accent,
    c.onAccent,
    c.danger,
  ];

  group('SetupColors', () {
    test('copyWith without arguments changes nothing', () {
      expect(fields(a.copyWith()), fields(a));
    });

    test('copyWith replaces exactly the given value', () {
      final copies = <SetupColors>[
        a.copyWith(background: probe),
        a.copyWith(surface: probe),
        a.copyWith(surfaceRaised: probe),
        a.copyWith(text: probe),
        a.copyWith(muted: probe),
        a.copyWith(line: probe),
        a.copyWith(accent: probe),
        a.copyWith(onAccent: probe),
        a.copyWith(danger: probe),
      ];
      for (var i = 0; i < copies.length; i++) {
        final f = fields(copies[i]);
        for (var j = 0; j < f.length; j++) {
          expect(
            f[j],
            i == j ? probe : fields(a)[j],
            reason: 'copy $i field $j',
          );
        }
      }
    });

    test('lerp without a target is the colors itself', () {
      expect(a.lerp(null, 0.5), same(a));
    });

    test('lerp blends every color', () {
      expect(fields(a.lerp(b, 0)), fields(a));
      expect(fields(a.lerp(b, 1)), fields(b));
      final mid = fields(a.lerp(b, 0.5));
      final from = fields(a);
      final to = fields(b);
      for (var i = 0; i < mid.length; i++) {
        expect(mid[i], Color.lerp(from[i], to[i], 0.5), reason: 'field $i');
      }
    });

    test('high contrast draws lines and muted text like the text', () {
      final hc = a.highContrast();
      expect(hc.line, a.text);
      expect(hc.muted, a.text);
      expect(hc.background, a.background);
    });
  });

  group('buildTheme', () {
    test('dark and light carry their colors and the brand fonts', () {
      for (final (brightness, colors) in [
        (Brightness.dark, a),
        (Brightness.light, b),
      ]) {
        final theme = buildTheme(brightness);
        expect(theme.brightness, brightness);
        expect(theme.extension<SetupColors>()!.background, colors.background);
        expect(theme.scaffoldBackgroundColor, colors.background);
        expect(theme.colorScheme.primary, colors.accent);
        expect(theme.colorScheme.onPrimary, colors.onAccent);
        expect(theme.colorScheme.error, colors.danger);
        expect(theme.textTheme.bodyMedium!.fontFamily, SetupFonts.body);
        expect(theme.textTheme.bodyMedium!.color, colors.text);
        expect(SetupFonts.brand, 'Syncopate');
      }
    });

    test('high contrast switches to strong lines', () {
      final normal = buildTheme(Brightness.light);
      final strong = buildTheme(Brightness.light, highContrast: true);
      expect(normal.extension<SetupColors>()!.line, b.line);
      expect(strong.extension<SetupColors>()!.line, b.text);
      double outlined(ThemeData t) =>
          t.outlinedButtonTheme.style!.side!.resolve(<WidgetState>{})!.width;
      expect(outlined(normal), 1);
      expect(outlined(strong), 2);
      double input(ThemeData t) =>
          (t.inputDecorationTheme.enabledBorder! as OutlineInputBorder)
              .borderSide
              .width;
      expect(input(normal), 1);
      expect(input(strong), 2);
    });

    test('checkbox and radio are filled only when selected', () {
      final theme = buildTheme(Brightness.dark);
      final selected = <WidgetState>{WidgetState.selected};
      final none = <WidgetState>{};
      expect(theme.checkboxTheme.fillColor!.resolve(selected), a.accent);
      expect(theme.checkboxTheme.fillColor!.resolve(none), Colors.transparent);
      expect(theme.radioTheme.fillColor!.resolve(selected), a.accent);
      expect(theme.radioTheme.fillColor!.resolve(none), a.muted);
    });
  });

  group('context.colors', () {
    testWidgets('reads the extension of the theme', (tester) async {
      late SetupColors found;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Builder(
            builder: (context) {
              found = context.colors;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found.background, b.background);
    });

    testWidgets('falls back to the dark colors without an extension', (
      tester,
    ) async {
      late SetupColors found;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.light),
          home: Builder(
            builder: (context) {
              found = context.colors;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found.background, a.background);
    });
  });
}
