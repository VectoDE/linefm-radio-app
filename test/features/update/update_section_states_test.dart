import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/features/update/update_section.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/gen/app_localizations_de.dart';
import 'package:linefm_radio/l10n/gen/app_localizations_en.dart';
import 'package:material_ui/material_ui.dart';

import '../feature_host.dart';

/// Controller that starts in a fixed state; the real transitions are tested
/// in update_controller_flow_test.dart.
class _Fixed extends UpdateController {
  _Fixed(this.initial);
  final UpdateState initial;

  /// Counts the taps on "Download" without starting a real one.
  static int downloads = 0;

  @override
  UpdateState build() => initial;

  @override
  Future<void> download({bool automatic = false}) async => downloads++;
}

SemVer _v(String s) => SemVer.tryParse(s)!;

FeatureHost _host(
  UpdateState state, {
  String version = '0.2.0',
  DesktopTarget? target = DesktopTarget.linux,
  List<String>? launched,
}) => FeatureHost(
  config: AppConfig(appVersion: version, updaterEnabled: true),
  extra: <Override>[
    updateTargetProvider.overrideWithValue(target),
    updateControllerProvider.overrideWith(() => _Fixed(state)),
    updateLauncherProvider.overrideWithValue(
      (path, _) async => launched?.add(path),
    ),
  ],
);

Future<void> _show(WidgetTester tester, FeatureHost host) => tester.pumpWidget(
  host.app(const UpdateSection(), locale: const Locale('en')),
);

UpdateChannel _selected(WidgetTester tester) => tester
    .widget<SegmentedButton<UpdateChannel>>(
      find.byType(SegmentedButton<UpdateChannel>),
    )
    .selected
    .single;

bool _enabled(WidgetTester tester, String label) => tester
    .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label))
    .enabled;

void main() {
  group('status text', () {
    final en = AppLocalizationsEn();
    final de = AppLocalizationsDe();

    test('says the version and the percentage', () {
      final available = UpdateState(
        UpdatePhase.available,
        version: _v('0.3.0'),
      );
      expect(updateStatusText(en, available), 'Version 0.3.0 is available.');
      final loading = UpdateState(
        UpdatePhase.downloading,
        version: _v('0.3.0'),
        progress: 0.426,
      );
      expect(
        updateStatusText(en, loading),
        'Downloading version 0.3.0 (42 %).',
      );
      expect(
        updateStatusText(en, const UpdateState(UpdatePhase.downloading)),
        contains('(0 %)'),
        reason: 'unknown progress counts as 0',
      );
      expect(
        updateStatusText(
          en,
          UpdateState(UpdatePhase.ready, version: _v('0.3.0')),
        ),
        'Version 0.3.0 is downloaded and verified.',
      );
      expect(
        updateStatusText(
          en,
          UpdateState(UpdatePhase.installing, version: _v('0.3.0')),
        ),
        'The installer for version 0.3.0 is running.',
      );
    });

    test('idle, inactive, checking and up to date', () {
      expect(
        updateStatusText(en, const UpdateState(UpdatePhase.inactive)),
        updateStatusText(en, const UpdateState(UpdatePhase.idle)),
      );
      expect(
        updateStatusText(en, const UpdateState(UpdatePhase.checking)),
        'Looking for new versions …',
      );
      expect(
        updateStatusText(en, const UpdateState(UpdatePhase.upToDate)),
        'You have the latest version.',
      );
    });

    test('every failure has its own message in both languages', () {
      for (final l10n in <AppLocalizations>[en, de]) {
        final texts = <String>{
          for (final f in UpdateFailure.values)
            updateStatusText(l10n, UpdateState(UpdatePhase.failed, failure: f)),
        };
        expect(texts, hasLength(UpdateFailure.values.length));
        expect(texts.every((t) => t.isNotEmpty), isTrue);
      }
    });

    test('failed without a reason reads like a network failure', () {
      expect(
        updateStatusText(en, const UpdateState(UpdatePhase.failed)),
        updateStatusText(
          en,
          const UpdateState(UpdatePhase.failed, failure: UpdateFailure.network),
        ),
      );
    });
  });

  group('section', () {
    testWidgets('downloading: progress bar, no second check', (tester) async {
      await _show(
        tester,
        _host(
          UpdateState(
            UpdatePhase.downloading,
            version: _v('0.3.0'),
            progress: 0.5,
          ),
        ),
      );
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 0.5);
      expect(find.text('Downloading version 0.3.0 (50 %).'), findsOneWidget);
      expect(_enabled(tester, 'Check now'), isFalse);
      expect(find.text('Download'), findsNothing);
    });

    testWidgets('offer: "Download" asks the controller, nothing else', (
      tester,
    ) async {
      _Fixed.downloads = 0;
      await _show(
        tester,
        _host(UpdateState(UpdatePhase.available, version: _v('0.3.0'))),
      );
      expect(_Fixed.downloads, 0);
      await tester.tap(find.text('Download'));
      expect(_Fixed.downloads, 1);
    });

    testWidgets('failed: message shown, check can be repeated', (tester) async {
      await _show(
        tester,
        _host(
          const UpdateState(
            UpdatePhase.failed,
            failure: UpdateFailure.checksumMismatch,
          ),
        ),
      );
      expect(
        find.text(AppLocalizationsEn().updateFailedChecksumMismatch),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(_enabled(tester, 'Check now'), isTrue);
    });

    testWidgets('installing: busy, nothing to press', (tester) async {
      await _show(
        tester,
        _host(UpdateState(UpdatePhase.installing, version: _v('0.3.0'))),
      );
      expect(_enabled(tester, 'Check now'), isFalse);
      expect(find.text('Install'), findsNothing);
      expect(find.text('Download'), findsNothing);
    });

    testWidgets('ready: install asks first, "Later" starts nothing', (
      tester,
    ) async {
      final launched = <String>[];
      await _show(
        tester,
        _host(
          UpdateState(
            UpdatePhase.ready,
            version: _v('0.3.0'),
            path: '/tmp/setup.AppImage',
          ),
          launched: launched,
        ),
      );
      expect(_enabled(tester, 'Check now'), isFalse);
      await tester.tap(find.text('Install'));
      await tester.pumpAndSettle();
      expect(find.text('Install version 0.3.0?'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(launched, isEmpty);
      expect(find.text('Install version 0.3.0?'), findsNothing);
    });

    testWidgets('ready: confirming starts the verified installer', (
      tester,
    ) async {
      final launched = <String>[];
      await _show(
        tester,
        _host(
          UpdateState(
            UpdatePhase.ready,
            version: _v('0.3.0'),
            path: '/tmp/setup.AppImage',
          ),
          launched: launched,
        ),
      );
      await tester.tap(find.text('Install'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Install'),
        ),
      );
      await tester.pumpAndSettle();
      expect(launched, <String>['/tmp/setup.AppImage']);
      expect(
        find.text('The installer for version 0.3.0 is running.'),
        findsOneWidget,
      );
    });

    testWidgets('channel shown follows the running version', (tester) async {
      await _show(
        tester,
        _host(const UpdateState(UpdatePhase.idle), version: '0.2.0-rc.1'),
      );
      expect(_selected(tester), UpdateChannel.rc);
    });

    testWidgets('beta and alpha builds show beta', (tester) async {
      await _show(
        tester,
        _host(const UpdateState(UpdatePhase.idle), version: '0.2.0-alpha.1'),
      );
      expect(_selected(tester), UpdateChannel.beta);
    });

    testWidgets('a channel chosen in the settings is shown and changed', (
      tester,
    ) async {
      final host = _host(const UpdateState(UpdatePhase.idle));
      await host.prefs.writeSettings(const AppSettings(updateChannel: 'rc'));
      await _show(tester, host);
      expect(_selected(tester), UpdateChannel.rc);
      await tester.tap(find.text('Stable'));
      await tester.pumpAndSettle();
      expect(_selected(tester), UpdateChannel.stable);
      expect(host.prefs.readSettings().updateChannel, 'stable');
    });

    testWidgets('without a desktop target the block is not shown', (
      tester,
    ) async {
      await _show(
        tester,
        _host(const UpdateState(UpdatePhase.inactive), target: null),
      );
      expect(find.text('Updates'), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });
  });
}
