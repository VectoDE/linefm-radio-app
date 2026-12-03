import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/features/update/update_notices.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/update/update_signing_fixture.dart';
import '../../support/in_memory_prefs_store.dart';
import '../feature_host.dart';

const String _dl =
    'https://github.com/VectoDE/linefm-radio-app/releases/download/v0.3.0';
const String _name = 'linefm-radio-0.3.0-windows-x64-setup.exe';
final List<int> _payload = utf8.encode('setup');

class _Sink implements DownloadSink {
  @override
  void add(List<int> chunk) {}
  @override
  Future<String> close() async => 'C:/tmp/$_name';
  @override
  Future<void> discard() async {}
}

MockClient _github() => MockClient((r) async {
  if (r.url.host == 'api.github.com') {
    return http.Response(
      jsonEncode(<Object?>[
        <String, Object?>{
          'tag_name': 'v0.3.0',
          'draft': false,
          'assets': <Object?>[
            <String, Object?>{
              'name': _name,
              'browser_download_url': '$_dl/$_name',
              'size': _payload.length,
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
      ]),
      200,
    );
  }
  final sumsText = '${sha256.convert(_payload)}  $_name\n';
  if (r.url.path.endsWith('SHA256SUMS.txt.sig')) {
    return http.Response.bytes(
      await signWithTestKey(utf8.encode(sumsText)),
      200,
    );
  }
  if (r.url.path.endsWith('SHA256SUMS.txt')) {
    return http.Response(sumsText, 200);
  }
  return http.Response.bytes(_payload, 200);
});

void main() {
  late List<String> launched;

  FeatureHost host({
    List<Override> extra = const <Override>[],
    bool autoInstall = false,
  }) {
    launched = <String>[];
    final prefs = InMemoryPrefsStore();
    unawaited(
      prefs.writeSettings(AppSettings(autoInstallUpdates: autoInstall)),
    );
    return FeatureHost(
      prefs: prefs,
      config: const AppConfig(appVersion: '0.2.0', updaterEnabled: true),
      extra: <Override>[
        updateTargetProvider.overrideWithValue(DesktopTarget.windows),
        updateServiceProvider.overrideWithValue(
          UpdateService(
            _github(),
            publicKeys: <List<int>>[testUpdatePublicKey],
          ),
        ),
        updateSinkFactoryProvider.overrideWithValue((_) => _Sink()),
        updateLauncherProvider.overrideWithValue(
          (path, target) async => launched.add(path),
        ),
        ...extra,
      ],
    );
  }

  Future<UpdateController> pump(
    WidgetTester tester,
    FeatureHost h, {
    Stream<void> Function()? webUpdates,
    VoidCallback? reload,
  }) async {
    await tester.pumpWidget(
      h.app(
        UpdateNotices(
          webUpdates: webUpdates ?? () => const Stream<void>.empty(),
          reload: reload ?? () {},
          child: const Text('body'),
        ),
        locale: const Locale('en'),
      ),
    );
    return ProviderScope.containerOf(tester.element(find.text('body')))
        .read(updateControllerProvider.notifier);
  }

  /// Work started by a tap runs in the test zone; it needs fake microtasks
  /// (pump) and real time (runAsync) in turns.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows the child untouched', (tester) async {
    await pump(tester, host());
    expect(find.text('body'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('background find: offer, then download, then install', (
    tester,
  ) async {
    final h = host();
    final controller = await pump(tester, h);

    await tester.runAsync(() => controller.checkNow(manual: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('LINEFM Radio 0.3.0 is available.'), findsOneWidget);
    expect(launched, isEmpty);

    await tester.tap(find.text('Download'));
    await settle(tester);
    expect(find.text('Version 0.3.0 is ready to install.'), findsOneWidget);
    expect(launched, isEmpty);

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(find.text('Install version 0.3.0?'), findsOneWidget);
    expect(launched, isEmpty);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Install'),
      ),
    );
    await settle(tester);
    expect(launched, <String>['C:/tmp/$_name']);
  });

  testWidgets('"Later" in the confirm dialog starts nothing', (tester) async {
    final h = host();
    final controller = await pump(tester, h);
    await tester.runAsync(() async {
      await controller.checkNow();
      await controller.download();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Install version 0.3.0?'), findsNothing);
    expect(launched, isEmpty);
    expect(
      ProviderScope.containerOf(tester.element(find.text('body')))
          .read(updateControllerProvider)
          .phase,
      UpdatePhase.ready,
    );
  });

  testWidgets('automatic install: notice, "Not now" keeps the download', (
    tester,
  ) async {
    final controller = await pump(tester, host(autoInstall: true));
    await tester.runAsync(() => controller.checkNow(manual: false));
    await settle(tester);
    expect(find.text('LINEFM Radio 0.3.0 is available.'), findsNothing);
    expect(
      find.text(
        'LINEFM Radio 0.3.0 is about to install. '
        'The app closes briefly for it.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Not now'));
    await tester.pump();
    final state = ProviderScope.containerOf(tester.element(find.text('body')))
        .read(updateControllerProvider);
    expect(state.phase, UpdatePhase.ready);
    expect(state.automatic, isFalse);
    expect(launched, isEmpty);
  });

  testWidgets('automatic install starts the installer after the notice', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      host(
        autoInstall: true,
        extra: <Override>[
          updateAutoInstallDelayProvider.overrideWithValue(
            const Duration(milliseconds: 30),
          ),
        ],
      ),
    );
    await tester.runAsync(() => controller.checkNow(manual: false));
    await settle(tester);
    expect(launched, hasLength(1));
  });

  testWidgets('"Check now" stays in the settings: no notice for the find', (
    tester,
  ) async {
    final controller = await pump(tester, host());
    await tester.runAsync(controller.checkNow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('new web build: reload notice, the action reloads', (
    tester,
  ) async {
    final updates = StreamController<void>();
    addTearDown(updates.close);
    var reloads = 0;
    await pump(
      tester,
      host(),
      webUpdates: () => updates.stream,
      reload: () => reloads++,
    );
    expect(find.text('A new version of the app is available.'), findsNothing);
    updates.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('A new version of the app is available.'), findsOneWidget);
    expect(reloads, 0);
    await tester.tap(find.text('Reload'));
    await tester.pump();
    expect(reloads, 1);
  });

  testWidgets('stops listening for web builds when it leaves the tree', (
    tester,
  ) async {
    var cancelled = false;
    final updates = StreamController<void>(onCancel: () => cancelled = true);
    await pump(tester, host(), webUpdates: () => updates.stream);
    await tester.pumpWidget(const SizedBox());
    expect(cancelled, isTrue);
    unawaited(updates.close());
  });
}
