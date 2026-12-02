@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:linefm_radio/app/document_lang_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

void main() {
  late String? original;

  setUp(() => original = web.document.documentElement!.getAttribute('lang'));

  tearDown(() {
    final root = web.document.documentElement!;
    if (original == null) {
      root.removeAttribute('lang');
    } else {
      root.setAttribute('lang', original!);
    }
  });

  test('sets the lang attribute of the root element', () {
    setDocumentLang('de');
    expect(web.document.documentElement!.getAttribute('lang'), 'de');
  });

  test('replaces a different language', () {
    setDocumentLang('de');
    setDocumentLang('en');
    expect(web.document.documentElement!.getAttribute('lang'), 'en');
  });

  test('does not touch the attribute when the language is unchanged', () {
    setDocumentLang('de');
    final root = web.document.documentElement!;
    final observer = web.MutationObserver(
      (JSArray<web.MutationRecord> _, web.MutationObserver _) {}.toJS,
    )..observe(root, web.MutationObserverInit(attributes: true));

    setDocumentLang('de');

    expect(observer.takeRecords().toDart, isEmpty);
    observer.disconnect();
  });

  test('does nothing without a root element', () {
    final root = web.document.documentElement!;
    root.remove();
    try {
      expect(web.document.documentElement, isNull);
      expect(() => setDocumentLang('fr'), returnsNormally);
    } finally {
      web.document.appendChild(root);
    }
    expect(web.document.documentElement, isNotNull);
    expect(web.document.documentElement!.getAttribute('lang'), isNot('fr'));
  });
}
