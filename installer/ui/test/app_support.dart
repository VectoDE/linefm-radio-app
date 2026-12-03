import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_setup/src/app.dart';
import 'package:linefm_setup/src/context.dart';
import 'package:linefm_setup/src/controller.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Window of the setup UI as the runner opens it.
void useSetupWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(844, 660);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The running setup with its fake engine connection.
class Harness {
  Harness(this.platform);

  final FakePlatform platform;
  final List<int> exits = [];
  late final SetupController controller;

  /// Time of the controller; move it to simulate elapsed time.
  DateTime now = DateTime(2026);

  void advance(Duration by) => now = now.add(by);
}

/// Pumps the setup app. [context] defaults to a fresh Windows installation.
Future<Harness> pumpSetup(
  WidgetTester tester, {
  SetupContext? context,
  Locale? locale = const Locale('de'),
  ThemeMode mode = ThemeMode.dark,
  String? licenseText = licenseSample,
  FakePlatform? platform,
  Widget Function(Widget app)? wrap,
}) async {
  useSetupWindow(tester);
  final h = Harness(platform ?? FakePlatform());
  h.controller = SetupController(
    context: context ?? installContext(),
    platform: h.platform,
    exit: h.exits.add,
    licenseText: licenseText,
    clock: () => h.now,
  );
  final app = SetupApp(
    controller: h.controller,
    locale: locale,
    themeMode: mode,
  );
  await tester.pumpWidget(wrap == null ? app : wrap(app));
  await tester.pumpAndSettle();
  return h;
}

/// Starts the engine from the options page and lets the page switch.
Future<void> startEngine(WidgetTester tester, Harness h) async {
  h.controller.goTo(SetupStep.options);
  await h.controller.next();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Installed version of the shared test context, for update scenarios.
Installed installed(String version, {Scope scope = Scope.user}) => Installed(
  version: version,
  scope: scope,
  dir: scope == Scope.user
      ? pathsFor(HostOs.windows).userDir
      : pathsFor(HostOs.windows).machineDir,
  desktop: true,
  startMenu: true,
  autostart: false,
);

/// Context built from a minimal context.json (no publisher, manufacturer or
/// size), as an old stub could write it.
SetupContext bareContext() => SetupContext.parse(
  '{"product":{"name":"LINEFM Radio","version":"1.0.0"},'
  r'"defaults":{"userDir":"C:\\Users\\a\\LINEFM Radio"}}',
);
