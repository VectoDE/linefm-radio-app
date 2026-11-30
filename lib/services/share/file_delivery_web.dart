import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// In the browser there is no freely selectable folder.
Future<String> saveToDownloadFolder(String fileName, Uint8List bytes) =>
    Future<String>.error(UnsupportedError('No downloads folder available.'));

/// Starts a file download via an invisible anchor with a blob URL.
void triggerBrowserDownload(String fileName, Uint8List bytes, String mime) {
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mime),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  // The browser still needs the URL briefly to start the download.
  Timer(const Duration(seconds: 10), () => web.URL.revokeObjectURL(url));
}
