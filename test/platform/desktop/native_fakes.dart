// The legacy window_manager/tray_manager API is the one the app builds on.
// ignore_for_file: deprecated_member_use

import 'dart:ui';

import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

/// Records every call to the window_manager API; queries answer from the
/// public fields. Methods listed in [failing] throw a [StateError].
class FakeWindowManager implements WindowManager {
  final List<String> calls = <String>[];
  final List<WindowListener> added = <WindowListener>[];
  final Set<String> failing = <String>{};

  bool maximized = false;
  bool minimized = false;
  bool onTop = false;
  Rect bounds = const Rect.fromLTWH(10, 20, 800, 600);
  Offset position = const Offset(42, 43);

  /// Calls whose name starts with [prefix].
  List<String> named(String prefix) =>
      calls.where((c) => c.startsWith(prefix)).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName
        .toString()
        .replaceFirst('Symbol("', '')
        .replaceFirst('")', '');
    final args = <Object?>[
      ...invocation.positionalArguments,
      for (final e in invocation.namedArguments.entries)
        // Defaults the app never changes are left out of the record.
        if (e.value != null &&
            !<Symbol>{#animate, #inactive, #vertically}.contains(e.key))
          '${e.key.toString().replaceFirst('Symbol("', '').replaceFirst('")', '')}'
              '=${e.value}',
    ];
    if (name == 'addListener') {
      added.add(invocation.positionalArguments.first as WindowListener);
      return null;
    }
    calls.add(args.isEmpty ? name : '$name(${args.join(', ')})');
    final failure = failing.contains(name) ? StateError(name) : null;
    if (failure != null) {
      return switch (name) {
        'isMaximized' ||
        'isMinimized' ||
        'isAlwaysOnTop' => Future<bool>.error(failure),
        'getBounds' => Future<Rect>.error(failure),
        _ => Future<void>.error(failure),
      };
    }
    return switch (name) {
      'isMaximized' => Future<bool>.value(maximized),
      'isMinimized' => Future<bool>.value(minimized),
      'isAlwaysOnTop' => Future<bool>.value(onTop),
      'getBounds' => Future<Rect>.value(bounds),
      'getPosition' => Future<Offset>.value(position),
      _ => Future<void>.value(),
    };
  }
}

/// Records every call to the tray_manager API.
class FakeTrayManager implements TrayManager {
  final List<String> calls = <String>[];
  final List<TrayListener> listeners = <TrayListener>[];
  final Set<String> failing = <String>{};
  bool supported = true;
  Menu? menu;
  String? tooltip;

  @override
  bool get isSupported => supported;

  @override
  void addListener(TrayListener listener) => listeners.add(listener);

  @override
  void removeListener(TrayListener listener) => listeners.remove(listener);

  Future<void> _call(String name) {
    calls.add(name);
    if (failing.contains(name)) return Future<void>.error(StateError(name));
    return Future<void>.value();
  }

  @override
  Future<void> setIcon(
    String iconPath, {
    bool isTemplate = false,
    TrayIconPosition iconPosition = TrayIconPosition.left,
    int iconSize = 18,
  }) => _call('setIcon');

  @override
  Future<void> setToolTip(String toolTip) {
    tooltip = toolTip;
    return _call('setToolTip');
  }

  @override
  Future<void> setContextMenu(Menu menu) {
    this.menu = menu;
    return _call('setContextMenu');
  }

  @override
  Future<void> popUpContextMenu({bool bringAppToFront = false}) =>
      _call('popUpContextMenu');

  @override
  Future<void> destroy() => _call('destroy');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
