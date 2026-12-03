// window_manager 0.7 only offers the previous API via `legacy.dart`
// (marked as deprecated); the native API has no close interception.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui';

import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/storage/shared_prefs_store.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/saved_bounds.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart';

/// Window title as in the web app (and in the Windows runner for the
/// single-instance lookup; keep it identical there).
const String desktopWindowTitle = 'LINEFM | Radio';

/// Mini window size.
const Size miniWindowSize = Size(360, 120);

/// Minimum size of the normal window (compact layout).
const Size normalWindowMinimum = Size(360, 520);

const Size _defaultWindowSize = Size(1280, 720);

// Keys outside `PrefsKeys`, so the app's consent logic is left untouched;
// values are written only with storage consent.
const String _consentKey = PrefsKeys.storageConsent;
const String _closeToTrayKey = PrefsKeys.closeToTray;
const String _windowKey = PrefsKeys.desktopWindow;
const String _miniKey = PrefsKeys.desktopMini;

/// Window implementation using window_manager.
class WindowManagerDesktopWindow with WindowListener implements DesktopWindow {
  /// [windowManager] and [isLinux] are seams for tests; by default the
  /// shared instance and the running platform are used.
  WindowManagerDesktopWindow(
    this._prefs, {
    WindowManager? windowManager,
    bool? isLinux,
  }) : _wm = windowManager ?? WindowManager.instance,
       _isLinux = isLinux ?? Platform.isLinux;

  final SharedPreferences? _prefs;
  final WindowManager _wm;
  final bool _isLinux;

  bool _closeToTray = true;
  bool _trayAvailable = true;
  bool _mini = false;
  bool _customTitleBar = false;
  Timer? _saveTimer;
  SavedBounds? _normalBounds;

  bool get _consent => _prefs?.getBool(_consentKey) ?? false;

  /// Reads the remembered values (only with storage consent).
  static bool readCloseToTray(SharedPreferences? prefs) {
    if (prefs == null || !(prefs.getBool(_consentKey) ?? false)) return true;
    return prefs.getBool(_closeToTrayKey) ?? true;
  }

  static bool readMiniOnTop(SharedPreferences? prefs) {
    final saved = _readMini(prefs);
    return saved?.onTop ?? true;
  }

  static ({Offset position, bool onTop})? _readMini(SharedPreferences? prefs) {
    if (prefs == null || !(prefs.getBool(_consentKey) ?? false)) return null;
    final parts = prefs.getString(_miniKey)?.split(';');
    if (parts == null || parts.length < 3) return null;
    final x = double.tryParse(parts[0]);
    final y = double.tryParse(parts[1]);
    if (x == null || y == null || x.abs() > 20000 || y.abs() > 20000) {
      return null;
    }
    return (position: Offset(x, y), onTop: parts[2] != '0');
  }

  /// Sets the title, minimum size and remembered size/position. Runs before
  /// `runApp`; the window only becomes visible with the first frame.
  Future<void> init({required bool closeToTray}) async {
    await _wm.ensureInitialized();
    _wm.addListener(this);
    _closeToTray = closeToTray;
    await _wm.setPreventClose(closeToTray);
    await _wm.setTitle(desktopWindowTitle);
    await _wm.setMinimumSize(normalWindowMinimum);
    await _hideSystemTitleBar();

    final saved = _consent
        ? SavedBounds.decode(
            _prefs?.getString(_windowKey),
            minimum: normalWindowMinimum,
          )
        : null;
    if (saved == null) {
      await _wm.setSize(_defaultWindowSize);
      await _wm.center();
    } else {
      await _wm.setBounds(saved.rect);
      if (saved.maximized) await _wm.maximize();
      _normalBounds = saved;
    }
  }

  /// true if the system bar is hidden and the app draws its own
  /// (`DesktopTitleBar`).
  bool get customTitleBar => _customTitleBar;

  /// Hides the system title bar. Windows keeps the frame, shadow, rounded
  /// corners (Windows 11), system menu and snapping (nativeapi leaves
  /// WS_CAPTION in place and only gives the top band to the content), macOS
  /// keeps the traffic-light buttons, Linux loses the GTK decoration. If this
  /// fails, the system bar stays and the app draws none.
  Future<void> _hideSystemTitleBar() async {
    try {
      await _applyHiddenTitleBar();
      _customTitleBar = true;
    } on Object catch (e) {
      logInfo('Custom title bar not possible: $e');
      _customTitleBar = false;
    }
  }

  Future<void> _applyHiddenTitleBar() => _wm.setTitleBarStyle(
    TitleBarStyle.hidden,
    // Windows: keeps WS_SYSMENU (Alt+Space, snap layouts), macOS: traffic
    // lights.
    windowButtonVisibility: !_isLinux,
  );

  /// Currently maximised (initial state of the custom bar).
  Future<bool> isMaximized() => _wm.isMaximized();

  @override
  Future<void> show() async {
    if (await _wm.isMinimized()) await _wm.restore();
    // Frames resume before the window appears, so it never shows a stale
    // picture.
    DesktopController.instance
      ..windowHidden.value = false
      ..windowMinimized.value = false;
    await _wm.show();
    await _wm.focus();
  }

  @override
  Future<void> hide() async {
    await _wm.hide();
    // The engine is not told the window is invisible; stop frames here.
    DesktopController.instance.windowHidden.value = true;
  }

  @override
  Future<void> setAlwaysOnTop({required bool value}) async {
    await _wm.setAlwaysOnTop(value);
    if (_mini) await _saveMini(onTop: value);
  }

  @override
  set trayAvailable(bool value) {
    _trayAvailable = value;
    if (!value) unawaited(setCloseToTray(value: false));
  }

  @override
  Future<void> setCloseToTray({required bool value}) async {
    _closeToTray = value && _trayAvailable;
    await _wm.setPreventClose(_closeToTray);
  }

  @override
  Future<void> enterMini({required bool alwaysOnTop}) async {
    if (_mini) return;
    // Remember the normal window before the mini window changes the values.
    _saveTimer?.cancel();
    final bounds = await _currentNormalBounds();
    _normalBounds = bounds;
    await _saveNormal(bounds);
    _mini = true;
    await _wm.setMinimumSize(miniWindowSize);
    if (await _wm.isMaximized()) await _wm.unmaximize();
    await _wm.setResizable(false);
    await _wm.setAsFrameless();
    final mini = _readMini(_prefs);
    final position = mini?.position ?? bounds.rect.topLeft;
    await _wm.setBounds(
      Rect.fromLTWH(
        position.dx,
        position.dy,
        miniWindowSize.width,
        miniWindowSize.height,
      ),
    );
    await _wm.setAlwaysOnTop(alwaysOnTop);
    await show();
  }

  @override
  Future<void> exitMini({required bool alwaysOnTop}) async {
    if (!_mini) return;
    _saveTimer?.cancel();
    await _saveMini(onTop: await _wm.isAlwaysOnTop());
    _mini = false;
    await _wm.setAlwaysOnTop(alwaysOnTop);
    // Back to the custom bar; the mini window's setAsFrameless is only
    // undone by the new style.
    if (_customTitleBar) {
      await _applyHiddenTitleBar();
    } else {
      await _wm.setTitleBarStyle(TitleBarStyle.normal);
    }
    await _wm.setResizable(true);
    await _wm.setMinimumSize(normalWindowMinimum);
    final bounds = _normalBounds;
    if (bounds != null) {
      await _wm.setBounds(bounds.rect);
      if (bounds.maximized) await _wm.maximize();
    }
    await show();
  }

  @override
  Future<void> quit() async {
    _saveTimer?.cancel();
    await _wm.setPreventClose(false);
    await _wm.destroy();
  }

  // ---------------------------------------------------------- Listener

  @override
  void onWindowClose() {
    if (_closeToTray) {
      unawaited(hide());
    } else {
      unawaited(quit());
    }
  }

  @override
  void onWindowMinimize() =>
      DesktopController.instance.windowMinimized.value = true;

  @override
  void onWindowRestore() =>
      DesktopController.instance.windowMinimized.value = false;

  // Focus does not pause animations (see DesktopController.windowMinimized),
  // but a focused window is never minimized; this also covers platforms that
  // restore without a restore event.
  @override
  void onWindowFocus() =>
      DesktopController.instance.windowMinimized.value = false;

  @override
  void onWindowResized() => _scheduleSave();

  @override
  void onWindowMoved() => _scheduleSave();

  @override
  void onWindowMaximize() => _scheduleSave();

  @override
  void onWindowUnmaximize() => _scheduleSave();

  // ---------------------------------------------------------- Saving

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), () {
      unawaited(_save());
    });
  }

  Future<void> _save() async {
    try {
      if (_mini) {
        await _saveMini(onTop: await _wm.isAlwaysOnTop());
        return;
      }
      final bounds = await _currentNormalBounds();
      _normalBounds = bounds;
      await _saveNormal(bounds);
    } on Object catch (e) {
      logInfo('Window position not saved: $e');
    }
  }

  /// While the window is maximised the last normal geometry is kept; maximising
  /// is only remembered as a flag.
  Future<SavedBounds> _currentNormalBounds() async {
    final maximized = await _wm.isMaximized();
    if (maximized && _normalBounds != null) {
      return SavedBounds(_normalBounds!.rect, maximized: true);
    }
    return SavedBounds(await _wm.getBounds(), maximized: maximized);
  }

  Future<void> _saveNormal(SavedBounds bounds) async {
    final prefs = _prefs;
    if (prefs == null || !_consent) return;
    await prefs.setString(_windowKey, bounds.encode());
  }

  Future<void> _saveMini({required bool onTop}) async {
    final prefs = _prefs;
    if (prefs == null || !_consent) return;
    final position = await _wm.getPosition();
    await prefs.setString(
      _miniKey,
      '${position.dx.round()};${position.dy.round()};${onTop ? 1 : 0}',
    );
  }
}
