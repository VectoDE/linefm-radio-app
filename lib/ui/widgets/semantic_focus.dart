import 'package:flutter/widgets.dart';

/// Builds its own semantics node for a control whose children are hidden
/// via `excludeSemantics` (card, play button, mini player, links), and passes
/// the keyboard focus on.
///
/// `excludeSemantics` also removes the focus flag of the inner InkWell.
/// Without compensation the element gets no `tabindex` on the web, and the
/// DOM does not follow the Flutter focus (screen readers get stuck). The
/// [builder] therefore receives:
///
/// - `focused`: an element in the subtree has keyboard focus. Set in
///   `Semantics(focused: ...)`, Flutter Web moves the DOM focus to this node.
/// - `onFocus`: for `Semantics(onFocus: ...)`. If the screen reader or the
///   browser sets the focus on the node, the first focusable element in the
///   subtree receives it.
/// - `child`: the subtree, wrapped in a focus observer.
///
/// The caller sets the semantics itself, together with `focusable: true`.
class SemanticFocus extends StatefulWidget {
  const SemanticFocus({super.key, required this.builder, required this.child});

  final Widget Function(
    BuildContext context,
    bool focused,
    VoidCallback onFocus,
    Widget child,
  )
  builder;

  final Widget child;

  @override
  State<SemanticFocus> createState() => _SemanticFocusState();
}

class _SemanticFocusState extends State<SemanticFocus> {
  final FocusNode _node = FocusNode(
    debugLabel: 'semantic-focus',
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _focused = false;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  void _onFocusChange(bool value) {
    if (!mounted || value == _focused) return;
    setState(() => _focused = value);
  }

  void _focusFirst() {
    for (final node in _node.descendants) {
      if (node.canRequestFocus && !node.skipTraversal) {
        node.requestFocus();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _focused,
    _focusFirst,
    Focus(
      focusNode: _node,
      includeSemantics: false,
      onFocusChange: _onFocusChange,
      child: widget.child,
    ),
  );
}
