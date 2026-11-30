import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:web/web.dart' as web;

/// Where the decision is kept; the privacy policy names this key.
const String _storageKey = 'linefm.trustpilot';

/// The official TrustBox loader. Only added after consent, and only when the
/// build allows it in the CSP (script-src, frame-src).
const String _scriptUrl =
    'https://widget.trustpilot.com/bootstrap/v5/tp.widget.bootstrap.min.js';

@JS('Trustpilot')
external _TrustpilotApi? get _api;

extension type _TrustpilotApi._(JSObject _) implements JSObject {
  external void loadFromElement(JSObject element, JSBoolean full);
}

TrustpilotBridge createTrustpilotBridge() => _WebTrustpilotBridge();

class _WebTrustpilotBridge implements TrustpilotBridge {
  /// Did this page load the script? A loaded script cannot be unloaded, so
  /// revoking then reloads the page (like web/analytics.js).
  bool _scriptAdded = false;

  @override
  bool? get decision {
    try {
      return switch (web.window.localStorage.getItem(_storageKey)) {
        'granted' => true,
        'denied' => false,
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  void _write(String? value) {
    try {
      value == null
          ? web.window.localStorage.removeItem(_storageKey)
          : web.window.localStorage.setItem(_storageKey, value);
    } on Object {
      // Private mode: the decision only counts for this session.
    }
  }

  void _revoke() {
    if (!_scriptAdded) return;
    // Let running writes finish, then start clean without the script.
    web.window.setTimeout(
      () {
        web.window.location.reload();
      }.toJS,
      300.toJS,
    );
  }

  @override
  void grant() => _write('granted');

  @override
  void deny() {
    _write('denied');
    _revoke();
  }

  @override
  void reset() {
    _write(null);
    _revoke();
  }

  void _render(web.HTMLElement element) {
    final api = _api;
    if (api != null) {
      api.loadFromElement(element, true.toJS);
      return;
    }
    if (_scriptAdded) return;
    _scriptAdded = true;
    final script = web.document.createElement('script') as web.HTMLScriptElement
      ..async = true
      ..src = _scriptUrl;
    script.addEventListener(
      'load',
      ((web.Event _) {
        _api?.loadFromElement(element, true.toJS);
      }).toJS,
    );
    web.document.head!.appendChild(script);
  }

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => HtmlElementView.fromTagName(
    tagName: 'div',
    onElementCreated: (Object element) {
      final div = element as web.HTMLElement
        ..className = 'trustpilot-widget'
        ..setAttribute('data-locale', locale)
        ..setAttribute('data-template-id', templateId)
        ..setAttribute('data-businessunit-id', businessUnitId)
        ..setAttribute('data-style-height', '100%')
        ..setAttribute('data-style-width', '100%')
        ..setAttribute('data-theme', dark ? 'dark' : 'light');
      final link = web.document.createElement('a') as web.HTMLAnchorElement
        ..href = profileUrl
        ..target = '_blank'
        ..rel = 'noopener'
        ..text = 'Trustpilot';
      div.appendChild(link);
      _render(div);
    },
  );
}
