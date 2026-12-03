@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:linefm_radio/services/trustpilot/trustpilot_dom_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

import '../../support/js_support.dart';

const _key = 'linefm.trustpilot';

/// `window.Trustpilot` stand-in that remembers the elements it was asked to
/// render.
class _FakeTrustpilot {
  _FakeTrustpilot() {
    api['loadFromElement'] = ((web.Element element, JSBoolean full) {
      rendered.add(element);
      fullFlags.add(full.toDart);
    }).toJS;
  }

  final JSObject api = JSObject();
  final List<web.Element> rendered = <web.Element>[];
  final List<bool> fullFlags = <bool>[];
}

/// A `localStorage` whose every access fails (private mode, blocked data).
JSObject _brokenStorage() => JSObject()
  ..['getItem'] = throwingFunction()
  ..['setItem'] = throwingFunction()
  ..['removeItem'] = throwingFunction();

void main() {
  final restores = <void Function()>[];
  late web.HTMLIFrameElement frame;
  late TrustpilotDom dom;

  Future<void> loaded(web.HTMLIFrameElement f) {
    final done = Completer<void>();
    f.addEventListener(
      'load',
      ((web.Event _) {
        if (!done.isCompleted) done.complete();
      }).toJS,
    );
    return done.future;
  }

  setUp(() async {
    web.window.localStorage.removeItem(_key);
    frame = web.HTMLIFrameElement()..srcdoc = '<p>frame</p>'.toJS;
    final ready = loaded(frame);
    web.document.body!.append(frame);
    await ready;
    dom = TrustpilotDom(frame.contentWindow!.location);
  });

  tearDown(() {
    for (final restore in restores.reversed) {
      restore();
    }
    restores.clear();
    frame.remove();
    web.window.localStorage.removeItem(_key);
  });

  test('the web version creates the browser side', () {
    expect(createTrustpilotDom(), isA<TrustpilotDom>());
  });

  group('consent', () {
    test('nothing stored means undecided', () {
      expect(dom.decision, isNull);
    });

    test('grant stores the decision', () {
      dom.grant();

      expect(web.window.localStorage.getItem(_key), 'granted');
      expect(dom.decision, isTrue);
    });

    test('deny stores the decision', () {
      dom.deny();

      expect(web.window.localStorage.getItem(_key), 'denied');
      expect(dom.decision, isFalse);
    });

    test('reset forgets the decision', () {
      dom.grant();
      dom.reset();

      expect(web.window.localStorage.getItem(_key), isNull);
      expect(dom.decision, isNull);
    });

    test('an unknown stored value counts as undecided', () {
      web.window.localStorage.setItem(_key, 'maybe');
      expect(dom.decision, isNull);
    });

    test('blocked storage means undecided and does not throw', () {
      restores.add(
        overrideProperty(
          web.window as JSObject,
          'localStorage',
          _brokenStorage(),
        ),
      );

      expect(dom.decision, isNull);
      expect(dom.grant, returnsNormally);
      expect(dom.deny, returnsNormally);
      expect(dom.reset, returnsNormally);
    });

    test('revoking without a loaded script does not reload', () {
      final timeouts = <JSFunction>[];
      restores.add(
        overrideProperty(
          web.window as JSObject,
          'setTimeout',
          ((JSFunction callback, JSNumber _) {
            timeouts.add(callback);
            return 1.toJS;
          }).toJS,
        ),
      );

      dom.deny();
      dom.reset();

      expect(timeouts, isEmpty);
    });
  });

  group('mount', () {
    late List<web.Node> headAppends;
    late _FakeTrustpilot fake;

    web.HTMLElement mount(TrustpilotDom target, {bool dark = false}) {
      final element = web.document.createElement('div') as web.HTMLElement;
      target.mount(
        element,
        businessUnitId: 'unit-1',
        templateId: 'template-1',
        profileUrl: 'https://www.trustpilot.example/review/linefm',
        locale: 'de-DE',
        dark: dark,
      );
      return element;
    }

    setUp(() {
      headAppends = <web.Node>[];
      fake = _FakeTrustpilot();
      // Capture the script instead of inserting it, so nothing is fetched.
      restores.add(
        overrideProperty(
          web.document.head! as JSObject,
          'appendChild',
          ((web.Node node) {
            headAppends.add(node);
            return node;
          }).toJS,
        ),
      );
    });

    test('builds the widget element with its data attributes', () {
      final element = mount(dom);

      expect(element.className, 'trustpilot-widget');
      expect(element.getAttribute('data-locale'), 'de-DE');
      expect(element.getAttribute('data-template-id'), 'template-1');
      expect(element.getAttribute('data-businessunit-id'), 'unit-1');
      expect(element.getAttribute('data-style-height'), '100%');
      expect(element.getAttribute('data-style-width'), '100%');
      expect(element.getAttribute('data-theme'), 'light');
      final link = element.firstElementChild! as web.HTMLAnchorElement;
      expect(link.href, 'https://www.trustpilot.example/review/linefm');
      expect(link.target, '_blank');
      expect(link.rel, 'noopener');
      expect(link.text, 'Trustpilot');
    });

    test('uses the dark theme when asked to', () {
      expect(mount(dom, dark: true).getAttribute('data-theme'), 'dark');
    });

    test('loads the Trustpilot script once and renders on load', () {
      final element = mount(dom);

      expect(headAppends, hasLength(1));
      final script = headAppends.single as web.HTMLScriptElement;
      expect(
        script.src,
        'https://widget.trustpilot.com/bootstrap/v5/tp.widget.bootstrap.min.js',
      );
      expect(script.async, isTrue);

      // The script finished but did not define the API: nothing to render.
      script.dispatchEvent(web.Event('load'));
      expect(fake.rendered, isEmpty);

      // The script defines the API when it loads.
      restores.add(overrideProperty(globalObject, 'Trustpilot', fake.api));
      script.dispatchEvent(web.Event('load'));
      expect(fake.rendered, [element]);
      expect(fake.fullFlags, [true]);
    });

    test('a second box does not add the script again', () {
      mount(dom);
      mount(dom);

      expect(headAppends, hasLength(1));
    });

    test('renders directly when the API is already there', () {
      restores.add(overrideProperty(globalObject, 'Trustpilot', fake.api));

      final element = mount(dom);

      expect(headAppends, isEmpty);
      expect(fake.rendered, [element]);
      expect(fake.fullFlags, [true]);
    });

    test('revoking after the script was added reloads the page', () async {
      final timeouts = <JSFunction>[];
      final delays = <int>[];
      restores.add(
        overrideProperty(
          web.window as JSObject,
          'setTimeout',
          ((JSFunction callback, JSNumber delay) {
            timeouts.add(callback);
            delays.add(delay.toDartInt);
            return 1.toJS;
          }).toJS,
        ),
      );
      mount(dom);
      (frame.contentWindow! as JSObject)['marker'] = 'before'.toJS;
      final reloaded = loaded(frame);

      dom.deny();

      expect(delays, [300]);
      expect((frame.contentWindow! as JSObject)['marker'].isUndefined, isFalse);
      timeouts.single.callAsFunction();
      await reloaded;
      expect((frame.contentWindow! as JSObject)['marker'].isUndefined, isTrue);
    });

    test('resetting after the script was added reloads as well', () {
      final timeouts = <JSFunction>[];
      restores.add(
        overrideProperty(
          web.window as JSObject,
          'setTimeout',
          ((JSFunction callback, JSNumber _) {
            timeouts.add(callback);
            return 1.toJS;
          }).toJS,
        ),
      );
      mount(dom);

      dom.reset();

      expect(timeouts, hasLength(1));
      expect(web.window.localStorage.getItem(_key), isNull);
    });
  });
}
