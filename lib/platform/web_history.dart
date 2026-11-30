/// Read/set the browser's address bar (web only, otherwise no effect).
library;

export 'web_history_stub.dart'
    if (dart.library.js_interop) 'web_history_web.dart';
