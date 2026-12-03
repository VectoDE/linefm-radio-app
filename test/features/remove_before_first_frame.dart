import 'package:flutter/widgets.dart';

/// Removes its child inside the first post-frame callback, i.e. before the
/// child's own first-frame callback runs, and unmounts it right away.
class RemoveBeforeFirstFrameCallback extends StatefulWidget {
  const RemoveBeforeFirstFrameCallback({super.key, required this.child});

  final Widget child;

  @override
  State<RemoveBeforeFirstFrameCallback> createState() =>
      _RemoveBeforeFirstFrameCallbackState();
}

class _RemoveBeforeFirstFrameCallbackState
    extends State<RemoveBeforeFirstFrameCallback> {
  bool _show = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() => _show = false);
      final owner = (context as Element).owner!;
      owner.buildScope(context as Element);
      // Elements are only unmounted (and `mounted` turns false) here.
      owner.finalizeTree();
    });
  }

  @override
  Widget build(BuildContext context) => _show ? widget.child : const SizedBox();
}
