import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// D-pad keys of a TV remote (and the arrow keys of a keyboard).
final Set<LogicalKeyboardKey> tvArrowKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
};

/// Digit keys 1 to 6 that switch the shell areas.
const List<LogicalKeyboardKey> shellDigitKeys = <LogicalKeyboardKey>[
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
];

/// Android TV: when nothing has the focus any more (not even a scope in
/// the shell), the key events never reach the shell and the D-pad is dead.
/// The first D-pad key then gives the focus back to [shell]; the same key
/// continues to the shell's key handler and moves the focus on.
/// Always returns false so the key is not consumed.
bool recoverTvFocus(KeyEvent event, FocusNode shell) {
  if (event is! KeyDownEvent) return false;
  final key = event.logicalKey;
  if (!tvArrowKeys.contains(key) && key != LogicalKeyboardKey.select) {
    return false;
  }
  final primary = FocusManager.instance.primaryFocus;
  if (primary == null || primary == FocusManager.instance.rootScope) {
    shell.requestFocus();
  }
  return false;
}

/// Android TV: up and down stay inside the shell area (rail, header,
/// content, player). Plain geometry jumped from a list row straight into
/// the player next to it. Inside an area the geometry still decides (grid of
/// stations); when it would leave the area, the Tab order continues instead.
bool moveFocusWithinArea({required bool down}) {
  final old = FocusManager.instance.primaryFocus;
  final context = old?.context;
  if (old == null || context == null) return false;
  // Every focusable context lies below the root traversal group.
  final area = FocusTraversalGroup.of(context);
  final direction = down ? TraversalDirection.down : TraversalDirection.up;
  final moved = old.focusInDirection(direction);
  // The focus change is applied in a microtask; apply it now so the check
  // below sees the new focus instead of the old one.
  FocusManager.instance.applyFocusChangesIfNeeded();
  final nowContext = FocusManager.instance.primaryFocus?.context;
  if (moved &&
      nowContext != null &&
      FocusTraversalGroup.maybeOf(nowContext) != area) {
    old.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (down) {
      old.nextFocus();
    } else {
      old.previousFocus();
    }
    // Handled either way: the focus is back in Tab order from the old place.
    return true;
  }
  return moved;
}
