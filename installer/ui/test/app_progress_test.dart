import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:material_ui/material_ui.dart';

import 'app_support.dart';
import 'support.dart';

const Locale _en = Locale('en');

void main() {
  group('progress page', () {
    testWidgets('starts without numbers and fills in as the engine reports', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: _en);
      await startEngine(tester, h);
      expect(find.text('Installing LINEFM Radio'), findsOneWidget);
      expect(find.text('Preparing …'), findsWidgets);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        isNull,
      );
      expect(
        find.text('Estimating time left … · Elapsed 0:00'),
        findsOneWidget,
      );

      h.platform.emit('phase copying');
      h.platform.emit('progress 1 4');
      await tester.pump();
      expect(find.text('Copying files …'), findsWidgets);
      expect(find.text('25 %'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.25,
      );
    });

    testWidgets('the clock runs on between engine messages', (tester) async {
      final h = await pumpSetup(tester, locale: _en);
      await startEngine(tester, h);
      h.platform.emit('progress 10 100');
      h.advance(const Duration(seconds: 3));
      h.platform.emit('progress 11 100');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('About 5 minutes left · Elapsed 0:03'), findsOneWidget);
      h.advance(const Duration(seconds: 62));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Elapsed 1:05'), findsOneWidget);
    });

    testWidgets('waiting for the system prompt and then cancelling', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: _en);
      await startEngine(tester, h);
      h.controller.waitingForElevation = true;
      h.controller.goTo(SetupStep.progress);
      await tester.pump();
      expect(find.text('Waiting for confirmation in Windows …'), findsWidgets);
      h.platform.emit('hello 1');
      await tester.pump();
      expect(find.text('Preparing …'), findsWidgets);
      await h.controller.cancelRunning();
      await tester.pump();
      expect(find.text('Undoing changes …'), findsWidgets);
    });

    testWidgets('uninstall names its own heading', (tester) async {
      final h = await pumpSetup(
        tester,
        locale: _en,
        context: uninstallContext(),
      );
      await h.controller.next();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Removing LINEFM Radio'), findsOneWidget);
    });
  });

  group('last page', () {
    Future<Harness> finish(
      WidgetTester tester, {
      SetupContext? context,
      String result = r'result 0 C:\Apps\LINEFM Radio',
      int exit = 0,
      List<String> log = const [],
    }) async {
      final h = await pumpSetup(tester, locale: _en, context: context);
      if (h.controller.isUninstall) {
        await h.controller.next();
        await tester.pump(const Duration(milliseconds: 400));
      } else {
        await startEngine(tester, h);
      }
      log.forEach(h.platform.emit);
      h.platform.emit(result);
      h.platform.exitsCtrl.add(exit);
      await tester.pumpAndSettle();
      return h;
    }

    testWidgets('an installation offers to start the app', (tester) async {
      final h = await finish(tester);
      expect(find.text('LINEFM Radio is installed'), findsOneWidget);
      expect(find.text(r'Installed in C:\Apps\LINEFM Radio'), findsOneWidget);
      await tester.tap(find.text('Start LINEFM Radio now'));
      await tester.pumpAndSettle();
      expect(h.controller.launchAfter, isFalse);
      await tester.tap(find.byKey(const ValueKey('primary')));
      await tester.pumpAndSettle();
      expect(h.platform.launched, isEmpty);
      expect(h.exits, [0]);
    });

    testWidgets('an update says so', (tester) async {
      await finish(
        tester,
        context: installContext(user: installed('1.1.0')),
        result: r'result 0 C:\Apps\LINEFM Radio',
      );
      expect(find.text('LINEFM Radio has been updated'), findsOneWidget);
    });

    testWidgets('an uninstall tells what happened to the user data', (
      tester,
    ) async {
      await finish(tester, context: uninstallContext(), result: 'result 0 ');
      expect(find.text('LINEFM Radio has been removed'), findsOneWidget);
      expect(
        find.text('Your settings and favourites are still saved.'),
        findsOneWidget,
      );
      expect(find.text('Start LINEFM Radio now'), findsNothing);
    });

    testWidgets('an uninstall with the user data deleted says so', (
      tester,
    ) async {
      final h = await pumpSetup(
        tester,
        locale: _en,
        context: uninstallContext(),
      );
      h.controller.setDeleteUserData(true);
      await h.controller.next();
      await tester.pump(const Duration(milliseconds: 400));
      h.platform.emit('result 0 ');
      h.platform.exitsCtrl.add(0);
      await tester.pumpAndSettle();
      expect(
        find.text('Your settings and favourites were deleted as well.'),
        findsOneWidget,
      );
    });

    testWidgets('a cancelled setup changed nothing', (tester) async {
      await finish(tester, result: 'result 2 Cancelled', exit: 2);
      expect(find.text('Cancelled'), findsWidgets);
      expect(find.text('Nothing was changed.'), findsOneWidget);
      expect(find.textContaining('Exit code'), findsNothing);
      expect(find.text('Details'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Close'), findsOneWidget);
    });

    testWidgets('a failure shows the message, the code and the details', (
      tester,
    ) async {
      await finish(
        tester,
        result: 'result 11 Not enough space on C:',
        exit: 11,
        log: ['log first line', 'log second line'],
      );
      expect(find.text('That did not work'), findsOneWidget);
      expect(
        find.text('There is not enough space on the drive.'),
        findsOneWidget,
      );
      expect(find.text('Not enough space on C:'), findsOneWidget);
      expect(find.text('Exit code 11'), findsOneWidget);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(find.textContaining('first line'), findsOneWidget);
      expect(find.textContaining('second line'), findsOneWidget);
    });

    testWidgets('a cancellation with a log still offers the details', (
      tester,
    ) async {
      await finish(
        tester,
        result: 'result 2 ',
        exit: 2,
        log: ['log rolled back'],
      );
      expect(find.text('Details'), findsOneWidget);
      expect(find.textContaining('Exit code'), findsNothing);
    });

    testWidgets('a failure without message and log is short', (tester) async {
      await finish(tester, result: 'result 3 ', exit: 3);
      expect(find.text('Installation failed.'), findsOneWidget);
      expect(find.text('Exit code 3'), findsOneWidget);
      expect(find.text('Details'), findsNothing);
    });

    testWidgets('a page reached without any result counts as failed', (
      tester,
    ) async {
      final h = await pumpSetup(tester, locale: _en);
      h.controller.goTo(SetupStep.done);
      await tester.pumpAndSettle();
      expect(find.text('That did not work'), findsOneWidget);
      expect(find.text('Exit code 3'), findsOneWidget);
    });
  });
}
