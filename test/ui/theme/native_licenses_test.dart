import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/ui/theme/native_licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default platform call is safe', () {
    registerNativeLicenses();
  });

  test('registers native libraries for Windows and Linux', () async {
    registerNativeLicenses(platform: TargetPlatform.windows);
    registerNativeLicenses(platform: TargetPlatform.linux);
    registerNativeLicenses(platform: TargetPlatform.android);
    registerNativeLicenses(platform: TargetPlatform.windows, web: true);

    final entries = await LicenseRegistry.licenses.toList();
    final packages = entries.expand((entry) => entry.packages).toSet();
    expect(packages, contains('libmpv'));
    expect(packages, contains('FFmpeg'));
  });

  test('native library notice contains license and source', () {
    const library = NativeLibrary('libx', 'LGPL', 'https://example.invalid');
    expect(library.notice, contains('libx'));
    expect(library.notice, contains('LGPL'));
    expect(library.notice, contains('https://example.invalid'));

    const noted = NativeLibrary(
      'liby',
      'GPL',
      'https://example.invalid/y',
      'A note.',
    );
    expect(noted.notice, contains('A note.'));
  });
}
