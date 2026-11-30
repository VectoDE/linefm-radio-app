import 'package:linefm_radio/data/storage/prefs_store.dart';

/// Web: deliberately a no-op. The data of the old web app lives in the
/// localStorage of the origin app.linecast.de and is not reachable under the
/// new domain app.linefm.de (same-origin policy). Reason in
/// webapp_migration.dart.
Future<void> migrateWebappData(PrefsStore store) async {}
