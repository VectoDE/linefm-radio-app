import 'package:web/web.dart' as web;

/// Sets the document's lang attribute (e.g. `de`, `en`).
void setDocumentLang(String languageCode) {
  final root = web.document.documentElement;
  if (root != null && root.getAttribute('lang') != languageCode) {
    root.setAttribute('lang', languageCode);
  }
}
