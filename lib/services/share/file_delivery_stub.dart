import 'dart:typed_data';

/// Not available on platforms without file access.
Future<String> saveToDownloadFolder(String fileName, Uint8List bytes) =>
    Future<String>.error(UnsupportedError('No downloads folder available.'));

/// Not available on platforms without a browser.
void triggerBrowserDownload(String fileName, Uint8List bytes, String mime) =>
    throw UnsupportedError('No browser download available.');
