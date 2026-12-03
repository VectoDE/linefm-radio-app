@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:linefm_radio/app/user_activation_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

import '../support/js_support.dart';

JSObject _activation({required bool hasBeenActive}) =>
    JSObject()..['hasBeenActive'] = hasBeenActive.toJS;

void main() {
  final navigator = web.window.navigator as JSObject;
  final restores = <void Function()>[];

  tearDown(() {
    for (final restore in restores.reversed) {
      restore();
    }
    restores.clear();
  });

  test('is false while the user has not interacted', () {
    restores.add(
      overrideProperty(
        navigator,
        'userActivation',
        _activation(hasBeenActive: false),
      ),
    );
    expect(hasUserActivation(), isFalse);
  });

  test('is true once the user has interacted', () {
    restores.add(
      overrideProperty(
        navigator,
        'userActivation',
        _activation(hasBeenActive: true),
      ),
    );
    expect(hasUserActivation(), isTrue);
  });

  test('attempts the start when the browser has no userActivation API', () {
    // The accessor lives on the prototype of the navigator object.
    final prototype =
        (globalObject['Navigator']! as JSObject)['prototype']! as JSObject;
    restores.add(removeProperty(prototype, 'userActivation'));
    expect(navigator.has('userActivation'), isFalse);
    expect(hasUserActivation(), isTrue);
  });
}
