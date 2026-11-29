import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/update_platform_stub.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/web_update_stub.dart';

void main() {
  group('platform without a desktop updater (web, mobile)', () {
    test('has no desktop target', () {
      expect(currentDesktopTarget(), isNull);
    });

    test('cannot create a download file or start an installer', () {
      expect(() => createDownloadSink('x.exe'), throwsUnsupportedError);
      expect(
        () => launchInstaller('x.exe', DesktopTarget.windows),
        throwsUnsupportedError,
      );
    });
  });

  group('web update outside the web', () {
    test('never reports a new build', () async {
      await expectLater(webUpdateAvailable(), emitsDone);
    });

    test('reloading is a no-op', () {
      expect(reloadWebApp, returnsNormally);
    });
  });
}
