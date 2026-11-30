// Migration of old web app data: deliberately a no-op on all platforms.
//
// Reason: the Flutter web app runs under the new domain app.linefm.de.
// localStorage is bound to the origin, so the data of the old web app
// (app.linecast.de) cannot be read from here. A migration would only be
// needed if app.linecast.de later pointed to the same app; that is not
// planned. The structure (conditional import) and the call in main() stay in
// place so this case can be added later without a rework: web app favorites
// are already read by FavoritesLogic.decode (format
// key/station/title/artist/artwork/stationLogo), and the keys match PrefsKeys.
export 'webapp_migration_stub.dart'
    if (dart.library.js_interop) 'webapp_migration_web.dart';
