import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:material_ui/material_ui.dart';

/// Gives an [AlertDialog] (or [Dialog]) an accessible name.
///
/// `Dialog` creates the node with `role: alertDialog`, but the label from
/// `AlertDialog.semanticLabel` ends up on an inner route node.
/// The web engine sets `aria-label` on the `role="alertdialog"` only if
/// this very node has `namesRoute` and carries a label; otherwise axe reports
/// `aria-dialog-name` (serious). This wrapper adds both on the role node.
class NamedDialog extends StatelessWidget {
  const NamedDialog({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(label: label, namesRoute: true, child: child);
}

/// Gives a bottom sheet the role `dialog` with an accessible name.
///
/// `showModalBottomSheet` only creates a route node with the generic name
/// "Dialog" (on the web `role="region"`). Screen readers then do not hear what
/// it is about, and tests cannot find the sheet by role and name. This
/// wrapper sets its own node with `role="dialog"` and [label] directly around
/// the content.
class NamedSheet extends StatelessWidget {
  const NamedSheet({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.dialog,
    namesRoute: true,
    label: label,
    child: child,
  );
}
