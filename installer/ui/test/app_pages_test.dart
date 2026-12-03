import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/app.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:linefm_setup/src/engine.dart';
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';
import 'support.dart';

/// Asset bundle without any assets: every image fails to load.
class _NoAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      Future<ByteData>.error(FlutterError('no asset $key'));
}

const Locale _en = Locale('en');

void main() {
  group('brand panel', () {
    testWidgets('lists the steps and the version of the offer', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSetup(tester, locale: _en);
      expect(find.text('RADIO SETUP'), findsOneWidget);
      expect(find.text('Version 1.2.0'), findsWidgets);
      expect(find.text('LineFM Studios'), findsWidgets);
      expect(find.bySemanticsLabel('Step 1 of 5: Welcome'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('uninstall has its own labels and steps', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSetup(tester, locale: _en, context: uninstallContext());
      expect(find.text('UNINSTALL'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 1 of 3: Confirm'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 2 of 3: Removing'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('no publisher means no publisher line', (tester) async {
      await pumpSetup(tester, locale: _en, context: bareContext());
      expect(find.text('LineFM Studios'), findsNothing);
      expect(find.text('Version 1.0.0'), findsWidgets);
    });

    testWidgets('a missing logo leaves an empty space', (tester) async {
      await pumpSetup(
        tester,
        locale: _en,
        wrap: (app) => DefaultAssetBundle(bundle: _NoAssets(), child: app),
      );
      await tester.pump();
      expect(find.text('LINEFM'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('welcome page', () {
    testWidgets('a fresh installation lists publisher, maker and size', (
      tester,
    ) async {
      await pumpSetup(tester, locale: _en);
      expect(find.text('Install LINEFM Radio'), findsOneWidget);
      expect(find.text('Publisher: LineFM Studios'), findsOneWidget);
      expect(find.text('Developer: Tim Hauke'), findsOneWidget);
      expect(find.text('Disk space required: 70 MB'), findsOneWidget);
    });

    testWidgets('a bare context shows none of those lines', (tester) async {
      await pumpSetup(tester, locale: _en, context: bareContext());
      expect(find.textContaining('Publisher'), findsNothing);
      expect(find.textContaining('Developer'), findsNothing);
      expect(find.textContaining('Disk space'), findsNothing);
    });

    testWidgets('an older installation is offered an update', (tester) async {
      await pumpSetup(
        tester,
        locale: _en,
        context: installContext(user: installed('1.1.0')),
      );
      expect(find.text('Update LINEFM Radio'), findsOneWidget);
      expect(find.textContaining('Version 1.1.0 is installed'), findsOneWidget);
    });

    testWidgets('the same version can be reinstalled', (tester) async {
      await pumpSetup(
        tester,
        locale: _en,
        context: installContext(user: installed('1.2.0')),
      );
      expect(find.textContaining('already installed'), findsOneWidget);
      expect(find.textContaining('You can reinstall it'), findsOneWidget);
    });

    testWidgets('a newer installation blocks the setup', (tester) async {
      final h = await pumpSetup(
        tester,
        locale: _en,
        context: installContext(user: installed('3.0.0')),
      );
      expect(find.textContaining('newer version 3.0.0'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('primary')))
            .onPressed,
        isNull,
      );
      expect(h.controller.canGoNext, isFalse);
    });
  });

  group('licence page', () {
    testWidgets('shows the text and the acceptance gates the button', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: _en);
      h.controller.goTo(SetupStep.license);
      await tester.pumpAndSettle();
      expect(find.textContaining('Beispieltext der Lizenz'), findsOneWidget);
      FilledButton next() =>
          tester.widget<FilledButton>(find.byKey(const ValueKey('primary')));
      expect(next().onPressed, isNull);
      await tester.tap(find.text('I accept the licence terms'));
      await tester.pumpAndSettle();
      expect(h.controller.licenseAccepted, isTrue);
      expect(next().onPressed, isNotNull);
      await tester.tap(find.text('I accept the licence terms'));
      await tester.pumpAndSettle();
      expect(h.controller.licenseAccepted, isFalse);
    });

    testWidgets('a missing licence text says where to read the terms', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: _en, licenseText: null);
      h.controller.goTo(SetupStep.license);
      await tester.pumpAndSettle();
      expect(find.textContaining('licence text is missing'), findsOneWidget);
    });

    testWidgets('back returns to the welcome page', (tester) async {
      final h = await pumpSetup(tester, locale: _en);
      h.controller.goTo(SetupStep.license);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(h.controller.step, SetupStep.welcome);
    });
  });

  group('options page', () {
    Future<Harness> options(
      WidgetTester tester, {
      SetupContext? context,
    }) async {
      final h = await pumpSetup(tester, locale: _en, context: context);
      h.controller.goTo(SetupStep.options);
      await tester.pumpAndSettle();
      return h;
    }

    TextField dirField(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField));

    testWidgets('typing a folder updates the controller and validates it', (
      tester,
    ) async {
      final h = await options(tester);
      await tester.enterText(find.byType(TextField), r'D:\Radio');
      await tester.pumpAndSettle();
      expect(h.controller.dir, r'D:\Radio');
      expect(
        find.textContaining('full path including the drive'),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), 'radio');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('full path including the drive'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(find.text('Please enter a destination folder.'), findsOneWidget);
    });

    testWidgets('Browse and a scope change write into the text field', (
      tester,
    ) async {
      final h = await options(tester);
      h.platform.folder = r'E:\Apps';
      await tester.tap(find.text('Browse …'));
      await tester.pumpAndSettle();
      expect(dirField(tester).controller!.text, r'E:\Apps\LINEFM Radio');
      expect(
        dirField(tester).controller!.selection,
        const TextSelection.collapsed(offset: r'E:\Apps\LINEFM Radio'.length),
      );
      h.controller.setScope(Scope.machine);
      await tester.pumpAndSettle();
      expect(h.controller.dir, r'E:\Apps\LINEFM Radio', reason: 'typed stays');
      h.controller.setDir(r'F:\Else');
      await tester.pumpAndSettle();
      expect(dirField(tester).controller!.text, r'F:\Else');
    });

    testWidgets('choosing everyone shows the shield and the new default', (
      tester,
    ) async {
      final h = await options(tester);
      expect(find.byIcon(Icons.admin_panel_settings_outlined), findsOneWidget);
      await tester.tap(find.text('Everyone on this PC'));
      await tester.pumpAndSettle();
      expect(h.controller.scope, Scope.machine);
      expect(
        dirField(tester).controller!.text,
        pathsFor(HostOs.windows).machineDir,
      );
      final group = tester.widget<RadioGroup<Scope>>(
        find.byType(RadioGroup<Scope>),
      );
      group.onChanged(null);
      expect(h.controller.scope, Scope.machine, reason: 'null is ignored');
      group.onChanged(Scope.user);
      expect(h.controller.scope, Scope.user);
    });

    testWidgets('an elevated setup needs no shield', (tester) async {
      await options(tester, context: installContext(elevated: true));
      expect(find.byIcon(Icons.admin_panel_settings_outlined), findsNothing);
    });

    testWidgets('the three options toggle', (tester) async {
      final h = await options(tester);
      for (final label in [
        'Desktop shortcut',
        'Start menu entry',
        'Start automatically when I sign in',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
      }
      await tester.pumpAndSettle();
      expect(
        (h.controller.desktop, h.controller.startMenu, h.controller.autostart),
        (false, false, true),
      );
    });

    testWidgets('the errors of a failed start are explained', (tester) async {
      final h = await options(tester);
      h.platform.startResult = StartResult.cancelledByUser;
      await tester.tap(find.byKey(const ValueKey('primary')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Installing for everyone needs'),
        findsOneWidget,
      );
      h.platform.startResult = StartResult.failed;
      await tester.tap(find.byKey(const ValueKey('primary')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Setup could not start'), findsOneWidget);
      expect(
        find.textContaining('Installing for everyone needs'),
        findsNothing,
      );
    });

    testWidgets('an update keeps scope and folder fixed', (tester) async {
      await options(tester, context: installContext(user: installed('1.1.0')));
      expect(dirField(tester).enabled, isFalse);
      expect(find.textContaining('keeps its scope and folder'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Browse …'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widgetList<RadioListTile<Scope>>(find.byType(RadioListTile<Scope>))
            .every((t) => t.enabled == false),
        isTrue,
      );
    });

    testWidgets('other systems name their own folders', (tester) async {
      await options(tester, context: installContext(os: HostOs.macos));
      expect(find.text('Everyone on this Mac'), findsOneWidget);
      expect(find.text('Keep in the Dock'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '/Applications/Radio');
      await tester.pumpAndSettle();
      expect(find.textContaining('ending in .app'), findsOneWidget);
    });
  });

  group('check rows', () {
    testWidgets('a row without a handler is disabled, a hint is shown', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CheckRow(label: 'Off', value: false, onChanged: null),
                CheckRow(
                  label: 'Hinted',
                  hint: 'A hint',
                  value: true,
                  onChanged: null,
                ),
              ],
            ),
          ),
        ),
      );
      final tiles = tester.widgetList<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(tiles.every((t) => t.onChanged == null), isTrue);
      expect(find.text('A hint'), findsOneWidget);
    });

    testWidgets('an undecided box counts as off', (tester) async {
      final values = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CheckRow(label: 'Box', value: true, onChanged: values.add),
          ),
        ),
      );
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged!(
        null,
      );
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged!(
        true,
      );
      expect(values, [false, true]);
    });
  });
}
