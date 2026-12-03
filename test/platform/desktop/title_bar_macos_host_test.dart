import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/mini_window.dart';
import 'package:linefm_radio/platform/desktop/title_bar.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/platform/desktop/window_occlusion.dart';
import 'package:linefm_radio/ui/theme/contrast.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_host.dart';
import 'title_bar_helpers.dart';

void main() {
  group('DesktopTitleBar macOS', () {
    testWidgets('no own buttons, room for the traffic lights', (tester) async {
      final caption = FakeCaption(CaptionStyle.macos);
      await tester.pumpWidget(buildBar(caption));

      expect(
        tester.getSize(find.byType(DesktopTitleBar)).height,
        TitleBarMetrics.heightMacos,
      );
      expect(find.byType(CaptionButton), findsNothing);
      expect(
        tester.getTopLeft(find.byType(Image)).dx,
        greaterThanOrEqualTo(TitleBarMetrics.macosTrafficLightInset),
      );
      expect(find.byKey(const ValueKey<String>('drag')), findsOneWidget);
    });
  });

  group('contrast (WCAG AA)', () {
    test('name, muted name and icons in dark and light', () {
      for (final c in <LinefmColors>[LinefmColors.dark, LinefmColors.light]) {
        expect(Contrast.ratio(c.text, c.background), greaterThan(7));
        expect(
          Contrast.ratio(c.muted, c.background),
          greaterThanOrEqualTo(Contrast.aaText),
        );
        // Icon on hover and press surface.
        for (final alpha in <double>[0.08, 0.12]) {
          final hover = Color.alphaBlend(
            c.text.withValues(alpha: alpha),
            c.background,
          );
          expect(
            Contrast.ratio(c.text, hover),
            greaterThanOrEqualTo(Contrast.aaText),
          );
          expect(
            Contrast.ratio(c.muted, hover),
            greaterThanOrEqualTo(Contrast.aaLarge),
          );
        }
        final pressed = Color.alphaBlend(
          TitleBarMetrics.closePressed,
          c.background,
        );
        expect(
          Contrast.ratio(TitleBarMetrics.onClose, pressed),
          greaterThanOrEqualTo(Contrast.aaText),
        );
      }
      expect(
        Contrast.ratio(TitleBarMetrics.onClose, TitleBarMetrics.closeHover),
        greaterThanOrEqualTo(Contrast.aaText),
      );
    });
  });

  group('DesktopHost with its own bar', () {
    late FakeCaption caption;
    late FakeWindow window;
    final desktop = DesktopController.instance;

    setUp(() {
      caption = FakeCaption(CaptionStyle.buttons);
      window = FakeWindow();
      desktop
        ..caption = caption
        ..window = window
        ..active = true;
    });

    tearDown(() {
      desktop
        ..caption = NoopWindowCaptionControls()
        ..window = const NoopDesktopWindow()
        ..active = false
        ..miniMode.value = false
        ..windowHidden.value = false
        ..windowMinimized.value = false
        ..windowOccluded.value = false
        ..alwaysOnTop.value = false;
    });

    testWidgets('fully covered: the runner signal turns tickers off', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      final bar = find.byType(DesktopTitleBar);

      await handleWindowOcclusionCall(
        const MethodCall('occluded', true),
        desktop,
      );
      await tester.pump();
      expect(bar, findsOneWidget);
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Unknown calls change nothing.
      await handleWindowOcclusionCall(const MethodCall('other'), desktop);
      expect(desktop.windowOccluded.value, isTrue);

      await handleWindowOcclusionCall(
        const MethodCall('occluded', false),
        desktop,
      );
      await tester.pump();
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isTrue);
      await disposeApp(tester, host);
    });

    testWidgets('minimized: tickers off, the picture stays painted', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      final bar = find.byType(DesktopTitleBar);

      desktop.windowMinimized.value = true;
      await tester.pump();
      expect(bar, findsOneWidget);
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);

      desktop.windowMinimized.value = false;
      await tester.pump();
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isTrue);
      await disposeApp(tester, host);
    });

    testWidgets('hidden in the tray: no painting, tickers off', (tester) async {
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      final bar = find.byType(DesktopTitleBar);
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isTrue);

      desktop.windowHidden.value = true;
      await tester.pump();
      final hiddenBar = find.byType(DesktopTitleBar, skipOffstage: false);
      expect(bar, findsNothing);
      expect(TickerMode.valuesOf(tester.element(hiddenBar)).enabled, isFalse);
      // Nothing schedules frames while hidden.
      expect(tester.binding.hasScheduledFrame, isFalse);

      desktop.windowHidden.value = false;
      await tester.pump();
      expect(bar, findsOneWidget);
      expect(TickerMode.valuesOf(tester.element(bar)).enabled, isTrue);
      await disposeApp(tester, host);
    });

    testWidgets('bar above the app, content below, mini without a bar', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      expect(find.byType(DesktopTitleBar), findsOneWidget);
      expect(tester.getTopLeft(find.byType(DesktopTitleBar)).dy, 0);
      // The app header starts below the bar, nothing lies beneath it.
      final header = find.bySemanticsLabel('LINEFM');
      expect(
        tester.getTopLeft(header.first).dy,
        greaterThanOrEqualTo(TitleBarMetrics.height),
      );
      expect(caption.resizeEnabled.last, isTrue);

      // Maximized: no handles, the app tree stays.
      caption.state.value = const WindowFrameState(maximized: true);
      await tester.pump();
      expect(caption.resizeEnabled.last, isFalse);
      expect(find.byType(CaptionButton), findsNWidgets(3));

      // Mini window: only the mini window, no second bar.
      await desktop.enterMini();
      await settleApp(tester);
      expect(window.calls, contains('enterMini'));
      expect(find.byType(MiniPlayerWindow), findsOneWidget);
      expect(find.byType(DesktopTitleBar), findsNothing);
      expect(find.byType(CaptionButton), findsNothing);

      await desktop.exitMini();
      await settleApp(tester);
      expect(find.byType(DesktopTitleBar), findsOneWidget);
      expect(find.byType(MiniPlayerWindow), findsNothing);
      await disposeApp(tester, host);
    });

    testWidgets('Tab stays in the content, the bar never comes first', (
      tester,
    ) async {
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);

      // As with native title bars: Tab runs through the app without entering the
      // Leiste zu springen (Fenster-Aktionen per Tastatur: Systemmenue).
      for (var i = 0; i < 60; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, isNotNull);
        expect(focusInBar(), isFalse, reason: 'step $i');
      }
      await disposeApp(tester, host);
    });

    testWidgets('without an own bar everything stays as before', (
      tester,
    ) async {
      desktop.caption = NoopWindowCaptionControls();
      useSize(tester, 1280, 720);
      final host = AppHost(settings: noAutoplay);
      await pumpApp(tester, host);
      expect(find.byType(DesktopTitleBar), findsNothing);
      await disposeApp(tester, host);
    });
  });
}
