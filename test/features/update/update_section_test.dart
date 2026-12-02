import 'dart:convert';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/features/update/update_section.dart';
import 'package:material_ui/material_ui.dart';

import '../feature_host.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download/v0.3.0';
const String _asset = 'linefm-radio-0.3.0-linux-x64-setup.AppImage';

/// One release 0.3.0 with installer and checksum file.
final String _releases = jsonEncode(<Object?>[
  <String, Object?>{
    'tag_name': 'v0.3.0',
    'draft': false,
    'assets': <Object?>[
      <String, Object?>{
        'name': _asset,
        'browser_download_url': '$_dl/$_asset',
        'size': 5,
      },
      <String, Object?>{
        'name': 'SHA256SUMS.txt',
        'browser_download_url': '$_dl/SHA256SUMS.txt',
        'size': 100,
      },
      <String, Object?>{
        'name': 'SHA256SUMS.txt.sig',
        'browser_download_url': '$_dl/SHA256SUMS.txt.sig',
        'size': 64,
      },
    ],
  },
]);

FeatureHost _host({required bool enabled, String releases = '[]'}) =>
    FeatureHost(
      config: AppConfig(appVersion: '0.2.0', updaterEnabled: enabled),
      extra: <Override>[
        updateTargetProvider.overrideWithValue(DesktopTarget.linux),
        updateServiceProvider.overrideWithValue(
          UpdateService(MockClient((_) async => http.Response(releases, 200))),
        ),
      ],
    );

void main() {
  testWidgets('off: points to the release page', (tester) async {
    final host = _host(enabled: false);
    await tester.pumpWidget(
      host.app(const UpdateSection(), locale: const Locale('en')),
    );
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('Check now'), findsNothing);
    await tester.tap(find.text('Open releases on GitHub'));
    expect(
      host.opened.single.toString(),
      'https://github.com/VectoDE/linefm-radio-app/releases',
    );
  });

  test('updater is off by default', () {
    expect(const AppConfig().updaterEnabled, isFalse);
    expect(AppConfig.fromEnvironment().updaterEnabled, isFalse);
  });

  testWidgets('channel, check now and status, accessible', (tester) async {
    final handle = tester.ensureSemantics();
    final host = _host(enabled: true);
    await tester.pumpWidget(
      host.app(const UpdateSection(), locale: const Locale('en')),
    );
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('Stable'), findsOneWidget);
    expect(find.text('Not checked yet.'), findsOneWidget);
    // Real async for the (fake) network round trip.
    await tester.runAsync(() async {
      await tester.tap(find.text('Check now'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('You have the latest version.'), findsOneWidget);
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    expect(host.prefs.readSettings().updateChannel, 'beta');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('new version: download and skip, nothing starts alone', (
    tester,
  ) async {
    final host = _host(enabled: true, releases: _releases);
    await tester.pumpWidget(
      host.app(const UpdateSection(), locale: const Locale('en')),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Check now'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('Version 0.3.0 is available.'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Install'), findsNothing);
    await tester.tap(find.text('Skip this version'));
    await tester.pumpAndSettle();
    expect(find.text('You have the latest version.'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    expect(host.prefs.readSettings().skippedUpdateVersion, '0.3.0');
  });

  testWidgets('switch "Install updates automatically": on, then off', (
    tester,
  ) async {
    final host = _host(enabled: true);
    await tester.pumpWidget(
      host.app(const UpdateSection(), locale: const Locale('en')),
    );
    expect(find.text('Install updates automatically'), findsOneWidget);
    expect(host.prefs.readSettings().autoInstallUpdates, isTrue);
    await tester.tap(find.text('Install updates automatically'));
    await tester.pump();
    expect(host.prefs.readSettings().autoInstallUpdates, isFalse);
  });

  testWidgets('off: no automatic-install switch', (tester) async {
    final host = _host(enabled: false);
    await tester.pumpWidget(
      host.app(const UpdateSection(), locale: const Locale('en')),
    );
    expect(find.text('Install updates automatically'), findsNothing);
  });
}
