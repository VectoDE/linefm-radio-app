import 'dart:async';

import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a notice when a link (shared link, widget, alarm
/// notification) wants to open a station that is no longer in the station list.
/// Belongs below `MaterialApp` (in the `builder`).
class StationUnavailableNotice extends StatefulWidget {
  const StationUnavailableNotice({super.key, required this.child, this.links});

  final Widget child;

  /// Only for tests; default is [DeepLinks.unavailable].
  @visibleForTesting
  final Stream<String>? links;

  @override
  State<StationUnavailableNotice> createState() =>
      _StationUnavailableNoticeState();
}

class _StationUnavailableNoticeState extends State<StationUnavailableNotice> {
  StreamSubscription<String>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = (widget.links ?? DeepLinks.unavailable).listen((_) => _show());
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _show() {
    if (!mounted) return;
    final text = AppLocalizations.of(context).stationUnavailable;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
