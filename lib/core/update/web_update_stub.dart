/// Fires when a new web build took over. Never fires outside the web.
Stream<void> webUpdateAvailable() => const Stream<void>.empty();

void reloadWebApp() {}
