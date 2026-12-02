// The tests drive the legacy hotkey_manager API that the implementation uses.
// ignore_for_file: deprecated_member_use

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotkey_manager/legacy.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/hotkeys.dart';
import 'package:linefm_radio/platform/desktop/hotkeys_impl.dart';

class _FakeManager implements HotKeyManager {
  final Map<KeyboardKey, HotKeyHandler?> handlers =
      <KeyboardKey, HotKeyHandler?>{};
  final Map<KeyboardKey, List<HotKeyModifier>?> modifiers =
      <KeyboardKey, List<HotKeyModifier>?>{};
  final List<KeyboardKey> unregistered = <KeyboardKey>[];

  /// Errors per key on register.
  final Map<KeyboardKey, Exception> failOn = <KeyboardKey, Exception>{};
  Exception? failUnregister;

  @override
  Future<void> register(
    HotKey hotKey, {
    HotKeyHandler? keyDownHandler,
    HotKeyHandler? keyUpHandler,
  }) async {
    final error = failOn[hotKey.key];
    if (error != null) throw error;
    handlers[hotKey.key] = keyDownHandler;
    modifiers[hotKey.key] = hotKey.modifiers;
  }

  @override
  Future<void> unregister(HotKey hotKey) async {
    final error = failUnregister;
    if (error != null) throw error;
    unregistered.add(hotKey.key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeActions implements DesktopActions {
  _FakeActions();

  final List<String> calls = <String>[];
  bool playing = false;

  @override
  bool get isPlaying => playing;

  @override
  Station get activeStation => stationsCatalog.first;

  @override
  Track? get currentTrack => null;

  @override
  double get volume => 0.5;

  @override
  Future<void> togglePlayback() async => calls.add('toggle');

  @override
  Future<void> startStation(Station station) async => calls.add('start');

  @override
  Future<void> stepStation(int delta) async => calls.add('step:$delta');

  @override
  Future<void> changeVolume(double delta) async => calls.add('vol:$delta');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DesktopController desktop;
  late _FakeManager manager;
  late _FakeActions actions;

  setUp(() {
    desktop = DesktopController.instance..miniMode.value = false;
    manager = _FakeManager();
    actions = _FakeActions();
    desktop.bindActions(actions);
  });

  tearDown(() => desktop.bindActions(null));

  Future<void> press(LogicalKeyboardKey key) async {
    manager.handlers[key]!(HotKey(key: key));
    await pumpEventQueue();
  }

  test(
    'Windows with SMTC: six shortcuts with Ctrl+Alt, no media keys',
    () async {
      final hotkeys = HotkeyManagerDesktopHotkeys(
        desktop,
        manager: manager,
        macOS: false,
        windows: true,
        smtc: () => true,
      );
      await hotkeys.register();
      expect(manager.handlers.keys, <KeyboardKey>[
        LogicalKeyboardKey.keyP,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.keyM,
      ]);
      expect(manager.modifiers[LogicalKeyboardKey.keyP], <HotKeyModifier>[
        HotKeyModifier.control,
        HotKeyModifier.alt,
      ]);

      await press(LogicalKeyboardKey.keyP);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.arrowLeft);
      await press(LogicalKeyboardKey.arrowUp);
      await press(LogicalKeyboardKey.arrowDown);
      expect(actions.calls, <String>[
        'toggle',
        'step:1',
        'step:-1',
        'vol:0.1',
        'vol:-0.1',
      ]);
      await press(LogicalKeyboardKey.keyM);
      expect(desktop.miniMode.value, isTrue);
      await desktop.exitMini();
    },
  );

  test('macOS uses Cmd, Linux registers no media keys', () async {
    await HotkeyManagerDesktopHotkeys(
      desktop,
      manager: manager,
      macOS: true,
      windows: false,
    ).register();
    expect(manager.modifiers[LogicalKeyboardKey.keyM], <HotKeyModifier>[
      HotKeyModifier.meta,
      HotKeyModifier.alt,
    ]);
    expect(manager.handlers, hasLength(6));
  });

  test('Windows without SMTC takes over the media keys', () async {
    final hotkeys = HotkeyManagerDesktopHotkeys(
      desktop,
      manager: manager,
      macOS: false,
      windows: true,
      smtc: () => false,
    );
    await hotkeys.register();
    expect(manager.handlers, hasLength(10));

    await press(LogicalKeyboardKey.mediaPlayPause);
    await press(LogicalKeyboardKey.mediaTrackNext);
    await press(LogicalKeyboardKey.mediaTrackPrevious);
    expect(actions.calls, <String>['toggle', 'step:1', 'step:-1']);

    // Stop only stops: nothing happens while idle.
    await press(LogicalKeyboardKey.mediaStop);
    expect(actions.calls, hasLength(3));
    actions.playing = true;
    await press(LogicalKeyboardKey.mediaStop);
    expect(actions.calls.last, 'toggle');
    desktop.bindActions(null);
    await press(LogicalKeyboardKey.mediaStop);
    expect(actions.calls, hasLength(4));
  });

  test('refused shortcuts are skipped, the rest is registered', () async {
    manager.failOn
      ..[LogicalKeyboardKey.mediaPlayPause] = PlatformException(
        code: 'unsupported_hotkey',
      )
      ..[LogicalKeyboardKey.mediaStop] = PlatformException(code: 'taken')
      ..[LogicalKeyboardKey.keyP] = Exception('no portal');
    final hotkeys = HotkeyManagerDesktopHotkeys(
      desktop,
      manager: manager,
      macOS: false,
      windows: true,
      smtc: () => false,
    );
    await hotkeys.register();
    expect(manager.handlers, hasLength(7));
    expect(
      manager.handlers.keys,
      isNot(contains(LogicalKeyboardKey.mediaStop)),
    );

    await hotkeys.unregisterAll();
    expect(manager.unregistered, hasLength(7));
    // Everything is forgotten: a second call removes nothing.
    await hotkeys.unregisterAll();
    expect(manager.unregistered, hasLength(7));
  });

  test('a failing removal does not stop the others', () async {
    final hotkeys = HotkeyManagerDesktopHotkeys(
      desktop,
      manager: manager,
      macOS: false,
      windows: false,
    );
    await hotkeys.register();
    manager.failUnregister = Exception('gone');
    await hotkeys.unregisterAll();
    manager.failUnregister = null;
    await hotkeys.unregisterAll();
    expect(manager.unregistered, isEmpty);
  });

  test('Windows asks the SMTC bridge by default', () async {
    await HotkeyManagerDesktopHotkeys(
      desktop,
      manager: manager,
      macOS: false,
      windows: true,
    ).register();
    // The test process has no SMTC bridge: the media keys are taken over.
    expect(manager.handlers, hasLength(10));
  });

  test('default construction uses the plugin and the running platform', () {
    expect(HotkeyManagerDesktopHotkeys(desktop), isA<DesktopHotkeys>());
  });

  group('smtcActive', () {
    test('false outside Windows', () {
      expect(HotkeyManagerDesktopHotkeys.smtcActiveWith(windows: false), false);
    });

    test('reports the loaded library on Windows', () {
      expect(
        HotkeyManagerDesktopHotkeys.smtcActiveWith(
          windows: true,
          initialized: () => true,
        ),
        isTrue,
      );
    });

    test('a failing probe counts as not running', () {
      expect(
        HotkeyManagerDesktopHotkeys.smtcActiveWith(
          windows: true,
          initialized: () => throw StateError('not loaded'),
        ),
        isFalse,
      );
    });

    test('without a loaded library SMTC is not running', () {
      // The test process never loads the Rust library.
      expect(
        HotkeyManagerDesktopHotkeys.smtcActiveWith(windows: true),
        isFalse,
      );
      expect(HotkeyManagerDesktopHotkeys.smtcActive, isFalse);
    });
  });

  test('the no-op variant does nothing', () async {
    const hotkeys = NoopDesktopHotkeys();
    await hotkeys.register();
    await hotkeys.unregisterAll();
  });
}
