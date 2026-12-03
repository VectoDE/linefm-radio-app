// hotkey_manager 0.4 only offers the previous API via `legacy.dart`
// (marked as deprecated).
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart'
    show LogicalKeyboardKey, PlatformException;
import 'package:hotkey_manager/legacy.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/hotkeys.dart';
// The SMTC bridge only runs if the Rust library was loaded; only this
// internal flag shows that. A second `SMTCWindows.initialize()` as a probe
// would be a double init.
// ignore: implementation_imports
import 'package:smtc_windows/src/rust/frb_generated.dart' show RustLib;

/// Global keyboard shortcuts using hotkey_manager (see [DesktopHotkeys]).
class HotkeyManagerDesktopHotkeys implements DesktopHotkeys {
  /// [manager], [macOS], [windows] and [smtc] replace the plugin and the
  /// platform checks in tests.
  HotkeyManagerDesktopHotkeys(
    this._desktop, {
    @visibleForTesting HotKeyManager? manager,
    @visibleForTesting bool? macOS,
    @visibleForTesting bool? windows,
    @visibleForTesting bool Function()? smtc,
  }) : _manager = manager ?? HotKeyManager.instance,
       _macOS = macOS ?? Platform.isMacOS,
       _windows = windows ?? Platform.isWindows,
       _smtc = smtc ?? (() => smtcActive);

  final DesktopController _desktop;
  final HotKeyManager _manager;
  final bool _macOS;
  final bool _windows;
  final bool Function() _smtc;
  final List<HotKey> _registered = <HotKey>[];

  /// Windows: is the SMTC bridge running? Then it receives the media keys
  /// from the system; a global shortcut on them would intercept them.
  static bool get smtcActive => smtcActiveWith();

  /// [smtcActive] with replaceable platform check and library probe (tests).
  @visibleForTesting
  static bool smtcActiveWith({bool? windows, bool Function()? initialized}) {
    if (!(windows ?? Platform.isWindows)) return false;
    try {
      return (initialized ?? _rustLibInitialized)();
    } on Object {
      return false;
    }
  }

  // ignore: invalid_use_of_internal_member
  static bool _rustLibInitialized() => RustLib.instance.initialized;

  @override
  Future<void> register() async {
    final mod = <HotKeyModifier>[
      if (_macOS) HotKeyModifier.meta else HotKeyModifier.control,
      HotKeyModifier.alt,
    ];
    await _add(
      HotKey(key: LogicalKeyboardKey.keyP, modifiers: mod),
      _desktop.togglePlayback,
    );
    await _add(
      HotKey(key: LogicalKeyboardKey.arrowRight, modifiers: mod),
      () => _desktop.stepStation(1),
    );
    await _add(
      HotKey(key: LogicalKeyboardKey.arrowLeft, modifiers: mod),
      () => _desktop.stepStation(-1),
    );
    await _add(
      HotKey(key: LogicalKeyboardKey.arrowUp, modifiers: mod),
      () => _desktop.changeVolume(0.1),
    );
    await _add(
      HotKey(key: LogicalKeyboardKey.arrowDown, modifiers: mod),
      () => _desktop.changeVolume(-0.1),
    );
    await _add(
      HotKey(key: LogicalKeyboardKey.keyM, modifiers: mod),
      _desktop.toggleMini,
    );

    // Media key fallback: Windows without SMTC only. Linux (MPRIS) and macOS
    // (audio_service) get the keys from the system.
    if (_windows && !_smtc()) {
      await _add(
        HotKey(key: LogicalKeyboardKey.mediaPlayPause),
        _desktop.togglePlayback,
      );
      await _add(HotKey(key: LogicalKeyboardKey.mediaStop), () async {
        if (_desktop.actions?.isPlaying ?? false) {
          await _desktop.togglePlayback();
        }
      });
      await _add(
        HotKey(key: LogicalKeyboardKey.mediaTrackNext),
        () => _desktop.stepStation(1),
      );
      await _add(
        HotKey(key: LogicalKeyboardKey.mediaTrackPrevious),
        () => _desktop.stepStation(-1),
      );
    }
  }

  Future<void> _add(HotKey hotKey, Future<void> Function() action) async {
    try {
      await _manager.register(
        hotKey,
        keyDownHandler: (_) => unawaited(action()),
      );
      _registered.add(hotKey);
    } on PlatformException catch (e) {
      if (e.code == 'unsupported_hotkey') {
        // hotkey_manager has no system code for this key (Windows: the
        // extended scan codes of the media keys are above 0xFF). This is a
        // platform limit of the package, not an app error; SMTC or the
        // system handles the media keys.
        logInfo(
          'Info: shortcut ${hotKey.key} cannot be registered on this '
          'platform (unsupported_hotkey).',
        );
      } else {
        logInfo('Shortcut not registered (${hotKey.key}): $e');
      }
    } on Object catch (e) {
      // Taken or not allowed by the system (e.g. Wayland without a portal).
      logInfo('Shortcut not registered (${hotKey.key}): $e');
    }
  }

  @override
  Future<void> unregisterAll() async {
    for (final hotKey in List<HotKey>.of(_registered)) {
      try {
        await _manager.unregister(hotKey);
      } on Object catch (e) {
        logInfo('Shortcut not removed: $e');
      }
    }
    _registered.clear();
  }
}
