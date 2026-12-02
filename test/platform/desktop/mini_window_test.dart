import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/mini_window.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/ui/widgets/play_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_host.dart';
import 'title_bar_helpers.dart';

void main() {
  final desktop = DesktopController.instance;
  late FakeWindow window;

  setUp(() {
    window = FakeWindow();
    desktop
      ..caption = FakeCaption(CaptionStyle.buttons)
      ..window = window
      ..active = true;
  });

  tearDown(() {
    desktop
      ..caption = NoopWindowCaptionControls()
      ..window = const NoopDesktopWindow()
      ..active = false
      ..miniMode.value = false
      ..alwaysOnTop.value = false;
  });

  Future<AppHost> openMini(WidgetTester tester) async {
    useSize(tester, MiniPlayerWindow.width, MiniPlayerWindow.height);
    final host = AppHost(settings: noAutoplay);
    await pumpApp(tester, host);
    await desktop.enterMini();
    await settleApp(tester);
    expect(find.byType(MiniPlayerWindow), findsOneWidget);
    return host;
  }

  Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
    await tester.tap(find.byTooltip(tooltip));
    await settleApp(tester);
  }

  testWidgets('station buttons step through the list', (tester) async {
    final host = await openMini(tester);
    final start = host.active;
    await tapTooltip(tester, 'Nächster Sender');
    expect(host.active, isNot(start));
    await tapTooltip(tester, 'Vorheriger Sender');
    expect(host.active, start);
    await disposeApp(tester, host);
  });

  testWidgets('play button starts playback', (tester) async {
    final host = await openMini(tester);
    expect(host.playback.state.status, isNot(PlayerStatus.playing));
    await tester.tap(
      find.descendant(
        of: find.byType(MiniPlayerWindow),
        matching: find.byType(PlayButton),
      ),
    );
    await settleApp(tester);
    expect(host.playback.state.status, PlayerStatus.playing);
    await disposeApp(tester, host);
  });

  testWidgets('pin toggles always on top', (tester) async {
    final host = await openMini(tester);
    final before = desktop.alwaysOnTop.value;
    expect(
      find.byIcon(before ? Icons.push_pin : Icons.push_pin_outlined),
      findsOneWidget,
    );
    await tapTooltip(tester, 'Immer im Vordergrund');
    expect(desktop.alwaysOnTop.value, !before);
    expect(
      find.byIcon(before ? Icons.push_pin_outlined : Icons.push_pin),
      findsOneWidget,
    );
    await disposeApp(tester, host);
  });

  testWidgets('enlarge button returns to the normal window', (tester) async {
    final host = await openMini(tester);
    await tapTooltip(tester, 'Fenster zeigen');
    expect(desktop.miniMode.value, isFalse);
    expect(window.calls.last, 'exitMini');
    expect(find.byType(MiniPlayerWindow), findsNothing);
    await disposeApp(tester, host);
  });

  testWidgets('Escape returns to the normal window', (tester) async {
    final host = await openMini(tester);
    Focus.of(
      tester.element(
        find.descendant(
          of: find.byType(MiniPlayerWindow),
          matching: find.byType(Overlay),
        ),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleApp(tester);
    expect(desktop.miniMode.value, isFalse);
    expect(window.calls.last, 'exitMini');
    await disposeApp(tester, host);
  });
}
