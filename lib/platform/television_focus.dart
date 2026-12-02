import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Android TV: puts the focus on the first control of every dialog and
/// sheet that opens. Without it the D-pad keys stay with the shell behind
/// the modal barrier and the focus moves on the page underneath.
class TelevisionModalFocus extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PopupRoute<dynamic> || previousRoute == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final context = route.subtreeContext;
      if (context == null || !context.mounted || !route.isCurrent) return;
      FocusScope.of(context).nextFocus();
    });
  }
}
