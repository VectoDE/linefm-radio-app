// The legacy window_manager API is the one the app builds on.
// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/platform/desktop/window_caption_impl.dart';
import 'package:window_manager/legacy.dart'
    show DragToMoveArea, DragToResizeArea;
import 'package:window_manager/window_manager.dart' show MaximizeButtonArea;

import 'native_fakes.dart';

void main() {
  late FakeWindowManager wm;

  setUp(() => wm = FakeWindowManager());

  WindowManagerCaptionControls controls({bool isLinux = false}) =>
      WindowManagerCaptionControls(
        style: CaptionStyle.buttons,
        windowManager: wm,
        isLinux: isLinux,
      );

  test('platform style follows the operating system', () {
    expect(
      WindowManagerCaptionControls.platformStyle(isMacOS: true),
      CaptionStyle.macos,
    );
    expect(
      WindowManagerCaptionControls.platformStyle(isMacOS: false),
      CaptionStyle.buttons,
    );
    expect(WindowManagerCaptionControls.platformStyle(), CaptionStyle.buttons);
  });

  test('registers as listener and starts with the given state', () {
    final c = WindowManagerCaptionControls(
      style: CaptionStyle.macos,
      maximized: true,
      windowManager: wm,
    );
    expect(wm.added, <Object>[c]);
    expect(c.style, CaptionStyle.macos);
    expect(c.frameState.value, const WindowFrameState(maximized: true));
  });

  test('buttons forward to the window', () async {
    final c = controls();
    await c.minimize();
    await c.toggleMaximize();
    wm.maximized = true;
    await c.toggleMaximize();
    await c.close();
    expect(wm.calls, <String>[
      'minimize',
      'isMaximized',
      'maximize',
      'isMaximized',
      'unmaximize',
      'close',
    ]);
  });

  test('window events update the frame state', () async {
    final c = controls()
      ..onWindowBlur()
      ..onWindowMaximize()
      ..onWindowEnterFullScreen();
    expect(
      c.frameState.value,
      const WindowFrameState(maximized: true, active: false, fullScreen: true),
    );
    c
      ..onWindowFocus()
      ..onWindowUnmaximize();
    expect(c.frameState.value, const WindowFrameState(fullScreen: true));

    wm.maximized = true;
    c.onWindowLeaveFullScreen();
    await Future<void>.delayed(Duration.zero);
    expect(c.frameState.value, const WindowFrameState(maximized: true));

    wm.maximized = false;
    c.onWindowRestore();
    await Future<void>.delayed(Duration.zero);
    expect(c.frameState.value, const WindowFrameState());
  });

  test('unreadable state after restore keeps the last value', () async {
    wm.failing.add('isMaximized');
    final c = controls()
      ..onWindowMaximize()
      ..onWindowRestore();
    await Future<void>.delayed(Duration.zero);
    expect(c.frameState.value.maximized, isTrue);
  });

  testWidgets('areas wrap the child in the window_manager widgets', (
    tester,
  ) async {
    const child = SizedBox(key: ValueKey<String>('child'));
    final c = controls();
    expect(c.dragArea(child), isA<DragToMoveArea>());
    expect(c.maximizeButtonArea(child), isA<MaximizeButtonArea>());
    expect(c.resizeArea(child, enabled: true), same(child));
  });

  testWidgets('Linux gets resize handles that can be switched off', (
    tester,
  ) async {
    const child = SizedBox();
    final c = controls(isLinux: true);
    final on = c.resizeArea(child, enabled: true) as DragToResizeArea;
    expect(on.resizeEdgeSize, linuxResizeEdge);
    expect(on.enableResizeEdges, isNull);
    final off = c.resizeArea(child, enabled: false) as DragToResizeArea;
    expect(off.enableResizeEdges, isEmpty);
  });

  test('default seams use the shared instance', () {
    expect(
      WindowManagerCaptionControls(style: CaptionStyle.buttons).style,
      CaptionStyle.buttons,
    );
  });

  group('WindowFrameState', () {
    test('copyWith, equality, hash and text', () {
      const s = WindowFrameState();
      expect(s.copyWith(), s);
      final changed = s.copyWith(
        maximized: true,
        active: false,
        fullScreen: true,
      );
      expect(changed.maximized, isTrue);
      expect(changed.active, isFalse);
      expect(changed.fullScreen, isTrue);
      expect(changed == s, isFalse);
      expect(s == const WindowFrameState(active: false), isFalse);
      expect(s == const WindowFrameState(fullScreen: true), isFalse);
      // ignore: unrelated_type_equality_checks
      expect(s == 'x', isFalse);
      expect(s.hashCode, const WindowFrameState().hashCode);
      expect(
        changed.toString(),
        'WindowFrameState(maximized: true, active: false, fullScreen: true)',
      );
    });
  });

  test('no-op caption controls keep the system bar', () async {
    final c = NoopWindowCaptionControls();
    const child = SizedBox();
    expect(c.style, CaptionStyle.none);
    expect(c.frameState.value, const WindowFrameState());
    await c.minimize();
    await c.toggleMaximize();
    await c.close();
    expect(c.dragArea(child), same(child));
    expect(c.maximizeButtonArea(child), same(child));
    expect(c.resizeArea(child, enabled: true), same(child));
  });
}
