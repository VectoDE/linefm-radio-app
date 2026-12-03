@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:linefm_radio/services/share/file_delivery_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

import '../../support/js_support.dart';

void main() {
  test('there is no downloads folder in the browser', () {
    expect(
      saveToDownloadFolder('a.txt', Uint8List(0)),
      throwsA(isA<UnsupportedError>()),
    );
  });

  group('triggerBrowserDownload', () {
    late List<web.HTMLAnchorElement> clicked;
    late List<String> revoked;
    late JSFunction clickListener;
    final restores = <void Function()>[];

    setUp(() {
      clicked = <web.HTMLAnchorElement>[];
      revoked = <String>[];
      // Swallow the click so the test browser does not start a download.
      clickListener = ((web.Event event) {
        event.preventDefault();
        clicked.add(event.target! as web.HTMLAnchorElement);
      }).toJS;
      web.document.addEventListener('click', clickListener);
      final urlClass = globalObject['URL']! as JSObject;
      final original = urlClass['revokeObjectURL']! as JSFunction;
      restores.add(
        overrideProperty(
          urlClass,
          'revokeObjectURL',
          ((JSString url) {
            revoked.add(url.toDart);
            original.callAsFunction(urlClass, url);
          }).toJS,
        ),
      );
    });

    tearDown(() {
      web.document.removeEventListener('click', clickListener);
      for (final restore in restores.reversed) {
        restore();
      }
      restores.clear();
    });

    test('clicks a hidden anchor that points to the file contents', () async {
      final timers = <CapturedTimer>[];
      final bodyChildren = web.document.body!.children.length;

      captureTimers(
        timers,
        () => triggerBrowserDownload(
          'report.csv',
          Uint8List.fromList(<int>[104, 105]),
          'text/csv',
        ),
      );

      expect(clicked, hasLength(1));
      final anchor = clicked.single;
      expect(anchor.download, 'report.csv');
      expect(anchor.href, startsWith('blob:'));
      expect(anchor.style.display, 'none');
      // The anchor is gone again after the click.
      expect(anchor.isConnected, isFalse);
      expect(web.document.body!.children.length, bodyChildren);

      final response = await web.window.fetch(anchor.href.toJS).toDart;
      final blob = await response.blob().toDart;
      expect(blob.type, 'text/csv');
      expect((await blob.text().toDart).toDart, 'hi');

      expect(timers, hasLength(1));
      expect(timers.single.duration, const Duration(seconds: 10));
      timers.single.fire();
    });

    test('revokes the blob URL after ten seconds', () {
      final timers = <CapturedTimer>[];

      captureTimers(
        timers,
        () => triggerBrowserDownload(
          'a.bin',
          Uint8List.fromList(<int>[1]),
          'application/octet-stream',
        ),
      );
      final url = clicked.single.href;

      expect(revoked, isEmpty);
      timers.single.fire();

      expect(revoked, [url]);
    });
  });
}
