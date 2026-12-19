@TestOn('browser')
library;

import 'package:linefm_radio/platform/web_history_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

String _address() {
  final l = web.window.location;
  return '${l.pathname}${l.search}${l.hash}';
}

void main() {
  late String startUrl;

  setUp(() => startUrl = web.window.location.href);

  tearDown(() => web.window.history.replaceState(null, '', startUrl));

  test('currentBrowserUri reports the address of the tab', () {
    expect(currentBrowserUri(), Uri.base);
    expect(currentBrowserUri()!.path, web.window.location.pathname);
  });

  test('replaces the entry by default and keeps the hash', () {
    web.window.history.replaceState(null, '', '/start#/home');
    final length = web.window.history.length;

    setBrowserPath('/station/a', query: 'x=1');
    setBrowserPath('/station/a', query: 'x=1');

    expect(web.window.location.pathname, '/station/a');
    expect(web.window.location.search, '?x=1');
    expect(web.window.location.hash, '#/home');
    expect(web.window.history.length, length);
  });

  test('pushes a new history entry when asked to', () {
    web.window.history.replaceState(null, '', '/start#/home');
    final length = web.window.history.length;

    setBrowserPath('/station/b', push: true);

    expect(web.window.location.pathname, '/station/b');
    expect(web.window.location.search, isEmpty);
    expect(web.window.history.length, length + 1);
  });

  test('an empty query leaves no question mark', () {
    setBrowserPath('/plain', query: '');
    expect(web.window.location.search, isEmpty);
    expect(web.window.location.pathname, '/plain');
  });

  test('does not touch the history when the address is unchanged', () {
    web.window.history.replaceState(null, '', '/same?q=1#/h');
    final length = web.window.history.length;

    setBrowserPath('/same', query: 'q=1', push: true);

    expect(web.window.history.length, length);
    expect(_address(), '/same?q=1#/h');
  });

  test('listenBrowserPop reports the path on popstate and can be stopped', () {
    web.window.history.replaceState(null, '', '/back/here');
    final seen = <String>[];

    final cancel = listenBrowserPop(seen.add);
    web.window.dispatchEvent(web.PopStateEvent('popstate'));
    expect(seen, ['/back/here']);

    cancel();
    web.window.dispatchEvent(web.PopStateEvent('popstate'));
    expect(seen, ['/back/here']);
  });
}
