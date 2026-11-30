import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_export.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';

/// Share, export, music service links (spec 2.2). Real implementation:
/// `SystemShareService`.
///
/// Errors are reported as an exception; the caller shows the matching
/// notice. Feedback on success ("Copied to the clipboard",
/// "Saved to ...") is sent by the service itself via `ShareFeedbackBus`.
abstract interface class ShareService {
  /// Shares "I am listening to ..." including the link to the station.
  Future<void> shareSong(Station station, Track track);

  /// Shares a finished text (e.g. "Share station").
  Future<void> shareText(String text);

  /// Exports the favorites as a file (CSV or text): on mobile via the
  /// share menu, web as a download, Linux/desktop in the downloads folder.
  Future<void> exportFavorites(List<Favorite> favorites, ExportFormat format);

  /// Opens a link outside the app (music services).
  Future<void> openUrl(Uri uri);
}
