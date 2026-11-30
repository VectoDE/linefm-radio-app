import 'package:linefm_radio/data/storage/prefs_store.dart';

/// Non-web: nothing to migrate. Also a no-op on web, reason in
/// webapp_migration.dart.
Future<void> migrateWebappData(PrefsStore store) async {}
