// Sets <html lang> on the web to match the resolved app language (screen
// readers, hyphenation). No effect on all other platforms.
export 'document_lang_stub.dart'
    if (dart.library.js_interop) 'document_lang_web.dart';
