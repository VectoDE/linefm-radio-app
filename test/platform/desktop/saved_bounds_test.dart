import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/platform/desktop/saved_bounds.dart';

void main() {
  const minimum = Size(360, 520);

  test('encoding and decoding are reversible', () {
    const bounds = SavedBounds(
      Rect.fromLTWH(40, 60, 1000, 700),
      maximized: true,
    );
    final back = SavedBounds.decode(bounds.encode(), minimum: minimum);
    expect(back, isNotNull);
    expect(back!.rect, const Rect.fromLTWH(40, 60, 1000, 700));
    expect(back.maximized, isTrue);
  });

  test('without a marker the window is not maximized', () {
    final back = SavedBounds.decode('10;20;800;600', minimum: minimum);
    expect(back?.maximized, isFalse);
  });

  test('nonsensical values are discarded', () {
    expect(SavedBounds.decode(null), isNull);
    expect(SavedBounds.decode('abc'), isNull);
    expect(SavedBounds.decode('1;2;3'), isNull);
    expect(SavedBounds.decode('x;2;800;600'), isNull);
    expect(SavedBounds.decode('NaN;2;800;600'), isNull);
    // too small for the layout
    expect(SavedBounds.decode('0;0;100;100', minimum: minimum), isNull);
    // huge or far away from any screen
    expect(SavedBounds.decode('0;0;20000;600'), isNull);
    expect(SavedBounds.decode('90000;0;800;600'), isNull);
  });
}
