@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:linefm_radio/services/cast/browser_cast_api.dart';
import 'package:linefm_radio/services/cast/browser_cast_bridge_web.dart';
import 'package:test/test.dart';

import '../../support/js_support.dart';

/// A stand-in for `window.linefmCast` (web/cast.js) that records every call.
class _FakeCast {
  _FakeCast() {
    api['supported'] = (() => supportedValue.toJS).toJS;
    api['state'] = (() => stateValue.toJS).toJS;
    api['grant'] = (() => calls.add('grant')).toJS;
    api['deny'] = (() => calls.add('deny')).toJS;
    api['reset'] = (() => calls.add('reset')).toJS;
    api['load'] = (() {
      calls.add('load');
      return resolvedPromise(loadResult.toJS);
    }).toJS;
    api['onChange'] = ((JSFunction listener) {
      calls.add('onChange');
      listeners.add(listener);
    }).toJS;
    api['castState'] = (() => 'CONNECTED'.toJS).toJS;
    api['deviceId'] = (() => 'device-1'.toJS).toJS;
    api['deviceName'] = (() => 'Living room'.toJS).toJS;
    api['requestSession'] = (() {
      calls.add('requestSession');
      return resolvedPromise(true.toJS);
    }).toJS;
    api['endSession'] = (() => calls.add('endSession')).toJS;
    api['loadMedia'] =
        ((
              JSString url,
              JSString contentType,
              JSString title,
              JSString artist,
              JSString album,
              JSString? image,
            ) {
              calls.add(
                'loadMedia:${url.toDart}|${contentType.toDart}|${title.toDart}|'
                '${artist.toDart}|${album.toDart}|${image?.toDart}',
              );
              return resolvedPromise(true.toJS);
            })
            .toJS;
    api['stopMedia'] = (() {
      calls.add('stopMedia');
      return resolvedPromise();
    }).toJS;
    api['setVolume'] = ((JSNumber volume) {
      calls.add('setVolume:${volume.toDartDouble}');
    }).toJS;
  }

  final JSObject api = JSObject();
  final List<String> calls = <String>[];
  final List<JSFunction> listeners = <JSFunction>[];
  bool supportedValue = true;
  bool loadResult = true;
  String stateValue = 'undecided';
}

void main() {
  final restores = <void Function()>[];

  _FakeCast install() {
    final fake = _FakeCast();
    restores.add(overrideProperty(globalObject, 'linefmCast', fake.api));
    return fake;
  }

  tearDown(() {
    for (final restore in restores.reversed) {
      restore();
    }
    restores.clear();
  });

  test('page without cast.js gets the no-op bridge', () {
    final bridge = createBrowserCastBridge();

    expect(bridge, isA<NoopBrowserCastBridge>());
    expect(bridge.supported, isFalse);
  });

  test('page with cast.js gets the web bridge', () {
    install();
    expect(createBrowserCastBridge(), isNot(isA<NoopBrowserCastBridge>()));
  });

  test('supported follows the page', () {
    final fake = install();
    final bridge = createBrowserCastBridge();

    expect(bridge.supported, isTrue);
    fake.supportedValue = false;
    expect(bridge.supported, isFalse);
  });

  test('decision maps the stored state', () {
    final fake = install();
    final bridge = createBrowserCastBridge();

    fake.stateValue = 'granted';
    expect(bridge.decision, isTrue);
    fake.stateValue = 'denied';
    expect(bridge.decision, isFalse);
    fake.stateValue = 'undecided';
    expect(bridge.decision, isNull);
  });

  test('forwards consent changes to the page', () {
    final fake = install();
    createBrowserCastBridge()
      ..grant()
      ..deny()
      ..reset();

    expect(fake.calls, ['grant', 'deny', 'reset']);
  });

  test('loadSdk resolves with the result of the page', () async {
    final fake = install();
    final bridge = createBrowserCastBridge();

    expect(await bridge.loadSdk(), isTrue);
    fake.loadResult = false;
    expect(await bridge.loadSdk(), isFalse);
    expect(fake.calls, ['load', 'load']);
  });

  test('onChange hands a callable listener to the page', () {
    final fake = install();
    var calls = 0;

    createBrowserCastBridge().onChange(() => calls++);
    fake.listeners.single.callAsFunction();

    expect(calls, 1);
  });

  test('reads cast state and device from the page', () {
    install();
    final bridge = createBrowserCastBridge();

    expect(bridge.castState, 'CONNECTED');
    expect(bridge.deviceId, 'device-1');
    expect(bridge.deviceName, 'Living room');
  });

  test('requestSession and endSession reach the page', () async {
    final fake = install();
    final bridge = createBrowserCastBridge();

    expect(await bridge.requestSession(), isTrue);
    bridge.endSession();

    expect(fake.calls, ['requestSession', 'endSession']);
  });

  test('loadMedia passes the metadata including the image', () async {
    final fake = install();

    final ok = await createBrowserCastBridge().loadMedia(
      url: 'https://stream.example/live',
      contentType: 'audio/mpeg',
      title: 'Song',
      artist: 'Artist',
      album: 'Album',
      imageUrl: 'https://img.example/cover.jpg',
    );

    expect(ok, isTrue);
    expect(fake.calls, [
      'loadMedia:https://stream.example/live|audio/mpeg|Song|Artist|Album|'
          'https://img.example/cover.jpg',
    ]);
  });

  test('loadMedia without an image passes null', () async {
    final fake = install();

    await createBrowserCastBridge().loadMedia(
      url: 'https://stream.example/live',
      contentType: 'audio/mpeg',
      title: 'Song',
      artist: 'Artist',
      album: 'Album',
    );

    expect(fake.calls.single, endsWith('|Album|null'));
  });

  test(
    'stopMedia waits for the page and setVolume forwards the level',
    () async {
      final fake = install();
      final bridge = createBrowserCastBridge();

      await bridge.stopMedia();
      bridge.setVolume(0.5);

      expect(fake.calls, ['stopMedia', 'setVolume:0.5']);
    },
  );
}
