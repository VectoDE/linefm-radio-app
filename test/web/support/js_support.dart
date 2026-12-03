import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('Object.getOwnPropertyDescriptor')
external JSObject? _getOwnPropertyDescriptor(JSObject target, JSString key);

@JS('Object.defineProperty')
external void _defineProperty(
  JSObject target,
  JSString key,
  JSObject descriptor,
);

@JS('Reflect.deleteProperty')
external JSBoolean _deleteProperty(JSObject target, JSString key);

@JS('Promise.resolve')
external JSPromise<JSAny?> resolvedPromise([JSAny? value]);

@JS('Promise.reject')
external JSPromise<JSAny?> rejectedPromise([JSAny? reason]);

/// Replaces [key] on [target] with [value] and returns a function that puts
/// the previous state (value, accessor or absence) back.
void Function() overrideProperty(JSObject target, String key, JSAny? value) {
  final previous = _getOwnPropertyDescriptor(target, key.toJS);
  _defineProperty(
    target,
    key.toJS,
    JSObject()
      ..['value'] = value
      ..['configurable'] = true.toJS
      ..['writable'] = true.toJS,
  );
  return () => _restore(target, key, previous);
}

/// Deletes [key] from [target] (e.g. a prototype accessor) and returns a
/// function that restores it.
void Function() removeProperty(JSObject target, String key) {
  final previous = _getOwnPropertyDescriptor(target, key.toJS);
  _deleteProperty(target, key.toJS);
  return () => _restore(target, key, previous);
}

void _restore(JSObject target, String key, JSObject? previous) {
  if (previous == null) {
    _deleteProperty(target, key.toJS);
  } else {
    _defineProperty(target, key.toJS, previous);
  }
}

void _fail() => throw StateError('stubbed failure');

/// A JS function that throws when called.
// ignore: unnecessary_lambdas (the closure must return void, not Never)
JSFunction throwingFunction() => (() {
  _fail();
}).toJS;

/// The browser's global object.
JSObject get globalObject => globalContext;

/// Lets promise reactions and zero-delay timers run.
Future<void> settle() async {
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// A timer the code under test asked for, captured instead of started.
class CapturedTimer implements Timer {
  CapturedTimer.once(this.duration, this._once) : _periodic = null;

  CapturedTimer.periodic(this.duration, this._periodic) : _once = null;

  final Duration duration;
  final void Function()? _once;
  final void Function(Timer)? _periodic;
  bool cancelled = false;

  bool get isPeriodic => _periodic != null;

  /// Runs the captured callback once, as the timer would.
  void fire() {
    if (_periodic != null) {
      _periodic(this);
    } else {
      _once!();
    }
  }

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled;

  @override
  int get tick => 0;
}

/// Runs [body] in a zone that records [Timer]s instead of scheduling them.
T captureTimers<T>(List<CapturedTimer> into, T Function() body) {
  return runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, f) {
        final timer = CapturedTimer.once(duration, f);
        into.add(timer);
        return timer;
      },
      createPeriodicTimer: (self, parent, zone, duration, f) {
        final timer = CapturedTimer.periodic(duration, f);
        into.add(timer);
        return timer;
      },
    ),
  );
}
