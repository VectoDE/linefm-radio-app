@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:linefm_radio/core/update/web_update_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

import '../../support/js_support.dart';

/// A stand-in for `navigator.serviceWorker`: a real event target plus the
/// members the code under test uses.
class _FakeContainer {
  _FakeContainer({required bool controlled}) {
    target['controller'] = controlled ? JSObject() : null;
    target['getRegistration'] = (() {
      registrationRequests++;
      return registration();
    }).toJS;
    final original = target['removeEventListener']! as JSFunction;
    target['removeEventListener'] = ((JSString type, JSFunction listener) {
      removed.add(type.toDart);
      original.callAsFunction(target, type, listener);
    }).toJS;
  }

  final JSObject target = web.EventTarget() as JSObject;
  final List<String> removed = <String>[];
  int registrationRequests = 0;
  // ignore: unnecessary_lambdas (tear-offs of external members are not allowed)
  JSPromise<JSAny?> Function() registration = () => resolvedPromise();

  void controllerChange() =>
      (target as web.EventTarget).dispatchEvent(web.Event('controllerchange'));
}

/// A registration whose `update()` resolves, or rejects when [fails].
JSObject _registration(List<int> updates, {bool fails = false}) => JSObject()
  ..['update'] = (() {
    updates.add(updates.length);
    return fails ? rejectedPromise('update failed'.toJS) : resolvedPromise();
  }).toJS;

void main() {
  final navigator = web.window.navigator as JSObject;
  final restores = <void Function()>[];

  void install(_FakeContainer container) => restores.add(
    overrideProperty(navigator, 'serviceWorker', container.target),
  );

  tearDown(() {
    for (final restore in restores.reversed) {
      restore();
    }
    restores.clear();
  });

  group('webUpdateAvailable', () {
    test('is empty when the browser has no service worker support', () async {
      final prototype =
          (globalObject['Navigator']! as JSObject)['prototype']! as JSObject;
      restores.add(removeProperty(prototype, 'serviceWorker'));

      expect(await webUpdateAvailable().toList(), isEmpty);
    });

    test('ignores the worker of the first visit, reports the next', () async {
      final container = _FakeContainer(controlled: false);
      install(container);
      final events = <void>[];
      final subscription = webUpdateAvailable().listen(events.add);

      container.controllerChange(); // first install takes control
      await settle();
      expect(events, isEmpty);

      container.controllerChange(); // a new build took over
      await settle();
      expect(events, hasLength(1));

      await subscription.cancel();
    });

    test('reports a takeover when the page already had a worker', () async {
      final container = _FakeContainer(controlled: true);
      install(container);
      final events = <void>[];
      final subscription = webUpdateAvailable().listen(events.add);

      container.controllerChange();
      await settle();
      container.controllerChange();
      await settle();

      expect(events, hasLength(2));
      await subscription.cancel();
    });

    test('cancelling stops the hourly check and the listener', () async {
      final container = _FakeContainer(controlled: true);
      install(container);
      final timers = <CapturedTimer>[];
      final stream = captureTimers(timers, webUpdateAvailable);
      final events = <void>[];
      final subscription = stream.listen(events.add);

      expect(timers, hasLength(1));
      expect(timers.single.isPeriodic, isTrue);
      expect(timers.single.duration, const Duration(hours: 1));

      await subscription.cancel();

      expect(timers.single.cancelled, isTrue);
      expect(container.removed, ['controllerchange']);
      container.controllerChange();
      await settle();
      expect(events, isEmpty);
    });

    test('the hourly check asks the registration to update', () async {
      final container = _FakeContainer(controlled: true);
      final updates = <int>[];
      container.registration = () => resolvedPromise(_registration(updates));
      install(container);
      final timers = <CapturedTimer>[];
      final subscription = captureTimers(
        timers,
        webUpdateAvailable,
      ).listen((_) {});

      timers.single.fire();
      await settle();

      expect(container.registrationRequests, 1);
      expect(updates, hasLength(1));
      await subscription.cancel();
    });

    test('the hourly check does nothing without a registration', () async {
      final container = _FakeContainer(controlled: true);
      // ignore: unnecessary_lambdas (tear-offs of external members are not allowed)
      container.registration = () => resolvedPromise();
      install(container);
      final timers = <CapturedTimer>[];
      final subscription = captureTimers(
        timers,
        webUpdateAvailable,
      ).listen((_) {});

      timers.single.fire();
      await settle();

      expect(container.registrationRequests, 1);
      await subscription.cancel();
    });

    test('the hourly check survives a failing update', () async {
      final container = _FakeContainer(controlled: true);
      final updates = <int>[];
      container.registration = () =>
          resolvedPromise(_registration(updates, fails: true));
      install(container);
      final timers = <CapturedTimer>[];
      final errors = <Object>[];
      final subscription = await runZonedGuarded(() async {
        final subscription = captureTimers(
          timers,
          webUpdateAvailable,
        ).listen((_) {});
        timers.single.fire();
        await settle();
        return subscription;
      }, (error, _) => errors.add(error));

      expect(updates, hasLength(1));
      expect(errors, isEmpty);
      await subscription!.cancel();
    });

    test('the hourly check survives a failing registration lookup', () async {
      final container = _FakeContainer(controlled: true);
      container.registration = () => rejectedPromise('no worker'.toJS);
      install(container);
      final timers = <CapturedTimer>[];
      final errors = <Object>[];
      final subscription = await runZonedGuarded(() async {
        final subscription = captureTimers(
          timers,
          webUpdateAvailable,
        ).listen((_) {});
        timers.single.fire();
        await settle();
        return subscription;
      }, (error, _) => errors.add(error));

      expect(container.registrationRequests, 1);
      expect(errors, isEmpty);
      await subscription!.cancel();
    });
  });

  group('reloadWebApp', () {
    test('reloads the given location', () async {
      final frame = web.HTMLIFrameElement()..srcdoc = '<p>one</p>'.toJS;
      final loaded = Completer<void>();
      frame.addEventListener(
        'load',
        ((web.Event _) {
          if (!loaded.isCompleted) loaded.complete();
        }).toJS,
      );
      web.document.body!.append(frame);
      // ignore: unnecessary_lambdas (tear-offs of external members are not allowed)
      addTearDown(() => frame.remove());
      await loaded.future;

      final frameWindow = frame.contentWindow! as JSObject;
      frameWindow['marker'] = 'before reload'.toJS;
      final reloaded = Completer<void>();
      frame.addEventListener(
        'load',
        ((web.Event _) => reloaded.complete()).toJS,
      );

      reloadWebApp(frame.contentWindow!.location);
      await reloaded.future;

      expect((frame.contentWindow! as JSObject)['marker'].isUndefined, isTrue);
    });
  });
}
