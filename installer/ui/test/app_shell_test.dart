import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/app.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:linefm_setup/src/engine.dart';
import 'package:linefm_setup/src/strings.dart';
import 'package:linefm_setup/src/theme.dart';
import 'package:linefm_setup/src/title_bar.dart';
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';
import 'support.dart';

/// Reports a close request while the platform stream is being listened to,
/// that is before the first frame.
class _EagerClosePlatform extends FakePlatform {
  @override
  Stream<void> get closeRequests => _EagerClose();
}

class _EagerClose extends Stream<void> {
  @override
  StreamSubscription<void> listen(
    void Function(void event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    onData?.call(null);
    return const Stream<void>.empty().listen(null);
  }
}

Finder _caption(String label) =>
    find.byWidgetPredicate((w) => w is SetupCaptionButton && w.label == label);

void main() {
  const settle = Duration(milliseconds: 400);

  group('close requests', () {
    testWidgets('one before the first frame is ignored', (tester) async {
      final h = await pumpSetup(tester, platform: _EagerClosePlatform());
      expect(find.byType(AlertDialog), findsNothing);
      expect(h.exits, isEmpty);
    });

    testWidgets('on the last page they end the setup with its result', (
      tester,
    ) async {
      final h = await pumpSetup(tester);
      h.controller.goTo(SetupStep.done);
      h.platform.closeCtrl.add(null);
      expect(h.exits, [ExitCode.cancelled]);
      h.controller.resultCode = ExitCode.ok;
      h.platform.closeCtrl.add(null);
      expect(h.exits, [ExitCode.cancelled, ExitCode.ok]);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('while the engine runs, confirming cancels it', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await startEngine(tester, h);
      h.platform.closeCtrl.add(null);
      await tester.pump(settle);
      expect(find.text('Cancel setup?'), findsOneWidget);
      await tester.tap(find.text('Yes, cancel'));
      await tester.pump(settle);
      expect(h.platform.sent, ['cancel']);
      expect(h.controller.cancelRequested, isTrue);
      h.platform.closeCtrl.add(null);
      await tester.pump(settle);
      expect(find.byType(AlertDialog), findsNothing, reason: 'already asked');
      expect(h.exits, isEmpty);
    });

    testWidgets('while the engine runs, continuing changes nothing', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await startEngine(tester, h);
      h.platform.closeCtrl.add(null);
      await tester.pump(settle);
      await tester.tap(find.text('Continue'));
      await tester.pump(settle);
      expect(h.platform.sent, isEmpty);
      expect(h.controller.cancelRequested, isFalse);
    });

    testWidgets('before the engine starts, confirming ends the setup', (
      tester,
    ) async {
      final h = await pumpSetup(tester);
      h.platform.closeCtrl.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Setup abbrechen?'), findsOneWidget);
      await tester.tap(find.text('Ja, abbrechen'));
      await tester.pumpAndSettle();
      expect(h.exits, [ExitCode.cancelled]);
    });

    testWidgets('dismissing the question counts as no', (tester) async {
      final h = await pumpSetup(tester);
      h.platform.closeCtrl.add(null);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(840, 300));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(h.exits, isEmpty);
    });

    testWidgets('the close button of the title bar asks, too', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await tester.tap(_caption('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel setup?'), findsOneWidget);
      expect(h.exits, isEmpty);
    });

    testWidgets('Cancel is disabled while the engine rolls back', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await startEngine(tester, h);
      Finder cancel() => find.widgetWithText(TextButton, 'Cancel');
      expect(tester.widget<TextButton>(cancel()).onPressed, isNotNull);
      h.platform.emit('phase finalizing');
      await tester.pump();
      expect(tester.widget<TextButton>(cancel()).onPressed, isNull);
      h.platform.emit('phase copying');
      await tester.pump();
      expect(tester.widget<TextButton>(cancel()).onPressed, isNotNull);
      await h.controller.cancelRunning();
      await tester.pump();
      expect(tester.widget<TextButton>(cancel()).onPressed, isNull);
    });
  });

  group('title bar', () {
    testWidgets('minimize and moving go to the runner', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await tester.tap(_caption('Minimise'));
      expect(h.platform.windowActions, ['minimize']);
      final title = tester.getTopLeft(find.text('LINEFM Radio Setup'));
      final g = await tester.startGesture(title + const Offset(2, 2));
      await g.up();
      expect(h.platform.windowActions, ['minimize', 'startDrag']);
    });

    testWidgets('the title follows install and uninstall', (tester) async {
      await pumpSetup(tester, locale: const Locale('en'));
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
        'LINEFM Radio Setup',
      );
      expect(find.text('LINEFM Radio Setup'), findsOneWidget);
      await pumpSetup(
        tester,
        locale: const Locale('en'),
        context: uninstallContext(),
      );
      expect(find.text('Uninstall LINEFM Radio'), findsOneWidget);
    });
  });

  group('running app question', () {
    testWidgets('Cancel keeps the app and tells the engine', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      await startEngine(tester, h);
      h.platform.emit('running\tLINEFM Radio');
      await tester.pump(settle);
      expect(find.text('LINEFM Radio is still running'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
      await tester.pump(settle);
      expect(h.platform.sent, ['keep']);
    });

    testWidgets('closing the question another way also keeps the app', (
      tester,
    ) async {
      final h = await pumpSetup(tester);
      await startEngine(tester, h);
      h.platform.emit('running\tLINEFM Radio');
      await tester.pump(settle);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump(settle);
      expect(h.platform.sent, ['keep']);
    });

    testWidgets('one question at a time, a later one is asked again', (
      tester,
    ) async {
      final h = await pumpSetup(tester);
      await startEngine(tester, h);
      h.platform.emit('running\tA');
      await tester.pump(settle);
      h.platform.emit('log noise');
      h.platform.emit('running\tA\tB');
      await tester.pump(settle);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Beenden und fortfahren'));
      await tester.pump(settle);
      expect(h.platform.sent, ['close']);
      h.platform.emit('running\tC');
      await tester.pump(settle);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('finish', () {
    testWidgets('a launch that fails shows a hint, the setup still ends', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      h.platform.launchResult = false;
      await startEngine(tester, h);
      h.platform.emit(r'result 0 C:\Apps\LINEFM Radio');
      h.platform.exitsCtrl.add(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('primary')));
      await tester.pumpAndSettle();
      expect(find.textContaining('could not be started'), findsOneWidget);
      expect(h.exits, [0]);
    });

    testWidgets('leaving before the launch answer shows nothing', (
      tester,
    ) async {
      final h = await pumpSetup(tester);
      h.platform.launchResult = false;
      final gate = h.platform.launchGate = Completer<void>();
      await startEngine(tester, h);
      h.platform.emit(r'result 0 C:\Apps\LINEFM Radio');
      h.platform.exitsCtrl.add(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('primary')));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the primary button names the next action', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('en'));
      String primary() =>
          (tester
                      .widget<FilledButton>(
                        find.byKey(const ValueKey('primary')),
                      )
                      .child!
                  as Text)
              .data!;
      expect(primary(), contains('Next'));
      h.controller.goTo(SetupStep.options);
      await tester.pump();
      expect(primary(), contains('Install'));
      h.controller.resultCode = ExitCode.failed;
      h.controller.goTo(SetupStep.done);
      await tester.pump();
      expect(primary(), contains('Close'));
      h.controller.resultCode = ExitCode.ok;
      h.controller.goTo(SetupStep.done);
      await tester.pump();
      expect(primary(), contains('Finish'));
    });

    testWidgets('an update says Update, an uninstall says Uninstall', (
      tester,
    ) async {
      final u = await pumpSetup(
        tester,
        locale: const Locale('en'),
        context: installContext(user: installed('1.1.0')),
      );
      u.controller.goTo(SetupStep.options);
      await tester.pump();
      expect(find.widgetWithText(FilledButton, 'Update'), findsOneWidget);
      await pumpSetup(
        tester,
        locale: const Locale('en'),
        context: uninstallContext(),
      );
      expect(find.widgetWithText(FilledButton, 'Uninstall'), findsOneWidget);
    });
  });

  group('look and language', () {
    testWidgets('without a fixed locale the system language is used', (
      tester,
    ) async {
      tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      await pumpSetup(tester, locale: null);
      expect(find.text('LINEFM Radio installieren'), findsOneWidget);
    });

    testWidgets('a new language reaches all pages', (tester) async {
      final h = await pumpSetup(tester, locale: const Locale('de'));
      expect(find.text('Weiter'), findsOneWidget);
      // Same texts again: nothing to rebuild for dependants.
      await tester.pumpWidget(
        SetupApp(
          controller: h.controller,
          locale: const Locale('de'),
          themeMode: ThemeMode.dark,
        ),
      );
      expect(find.text('Weiter'), findsOneWidget);
      await tester.pumpWidget(
        SetupApp(
          controller: h.controller,
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Weiter'), findsNothing);
    });

    testWidgets('Windows high contrast gives strong lines', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpSetup(tester);
      final colors = tester.element(find.byType(SetupShell)).colors;
      expect(colors.line, colors.text);
    });

    testWidgets('reduced motion switches pages without animation', (
      tester,
    ) async {
      AnimatedSwitcher switcher() =>
          tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
      await pumpSetup(tester);
      expect(switcher().duration, const Duration(milliseconds: 180));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpSetup(tester);
      expect(switcher().duration, Duration.zero);
    });

    testWidgets('SetupScope falls back to English without a scope', (
      tester,
    ) async {
      late S found;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            found = SetupScope.of(context);
            return const SizedBox();
          },
        ),
      );
      expect(found, S.english);
    });

    testWidgets('light theme renders the shell', (tester) async {
      await pumpSetup(tester, mode: ThemeMode.light);
      expect(
        tester.element(find.byType(SetupShell)).colors.background,
        SetupColors.light.background,
      );
    });
  });
}
