/// Current address of the tab; never available outside the browser.
Uri? currentBrowserUri() => null;

/// Sets the path (and query) of the address bar without reloading. [push]
/// creates a new history entry (back button), otherwise it replaces.
void setBrowserPath(String path, {String? query, bool push = false}) {}

/// Back/forward in the browser; [onChange] receives the new path. Returns the
/// unsubscribe callback.
void Function() listenBrowserPop(void Function(String path) onChange) => () {};
