@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:linefm_radio/core/perf/perf_marks_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

import '../../support/js_support.dart';

void main() {
  tearDown(() => web.window.performance.clearMarks());

  test('writes a prefixed User Timing mark', () {
    writeMark('first-frame');

    final marks = web.window.performance
        .getEntriesByName('linefm:first-frame', 'mark')
        .toDart;
    expect(marks, hasLength(1));
    expect(marks.single.entryType, 'mark');
  });

  test('writes one mark per call', () {
    writeMark('tick');
    writeMark('tick');

    expect(
      web.window.performance.getEntriesByName('linefm:tick', 'mark').toDart,
      hasLength(2),
    );
  });

  test('swallows errors when the User Timing API fails', () {
    final restore = overrideProperty(
      web.window.performance as JSObject,
      'mark',
      throwingFunction(),
    );
    try {
      expect(() => writeMark('broken'), returnsNormally);
    } finally {
      restore();
    }
    expect(
      web.window.performance.getEntriesByName('linefm:broken', 'mark').toDart,
      isEmpty,
    );
  });
}
