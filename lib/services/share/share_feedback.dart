import 'dart:async';

import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum ShareFeedbackKind {
  /// Text is in the clipboard (sharing not available).
  copied,

  /// File is in the downloads folder ([ShareFeedback.path]).
  savedTo,

  /// Sharing failed.
  failed,
}

class ShareFeedback {
  const ShareFeedback(this.kind, {this.path});

  final ShareFeedbackKind kind;
  final String? path;
}

/// Feedback of the share service to the UI. Static, so that the
/// service (built in `providers.dart` without context) and the listener in the app
/// find each other without further wiring.
class ShareFeedbackBus {
  ShareFeedbackBus._();

  static final StreamController<ShareFeedback> _controller =
      StreamController<ShareFeedback>.broadcast();

  static Stream<ShareFeedback> get stream => _controller.stream;

  static void emit(ShareFeedback feedback) => _controller.add(feedback);
}

/// Shows the feedback as a SnackBar. Belongs below `MaterialApp`
/// (e.g. in the `builder`) so that language and ScaffoldMessenger exist.
class ShareFeedbackListener extends StatefulWidget {
  const ShareFeedbackListener({super.key, required this.child, this.stream});

  final Widget child;

  /// Only for tests; default is [ShareFeedbackBus.stream].
  @visibleForTesting
  final Stream<ShareFeedback>? stream;

  @override
  State<ShareFeedbackListener> createState() => _ShareFeedbackListenerState();
}

class _ShareFeedbackListenerState extends State<ShareFeedbackListener> {
  StreamSubscription<ShareFeedback>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = (widget.stream ?? ShareFeedbackBus.stream).listen(_show);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _show(ShareFeedback feedback) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final text = switch (feedback.kind) {
      ShareFeedbackKind.copied => l10n.shareCopied,
      ShareFeedbackKind.savedTo => l10n.favoritesExportSavedTo(
        feedback.path ?? '',
      ),
      ShareFeedbackKind.failed => l10n.shareFailed,
    };
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
