import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/net/external_url_policy.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a URL outside the app. Tests override the provider.
typedef UrlOpener = Future<bool> Function(Uri uri);

final urlOpenerProvider = Provider<UrlOpener>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Opens [url] and, on failure, shows the hint "The link could not be
/// opened." as a SnackBar. Only `https` to allowed hosts and
/// `mailto:` are opened ([isAllowedExternalUri]).
Future<void> openExternalUrl(
  BuildContext context,
  WidgetRef ref,
  String url,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final message = AppLocalizations.of(context).linkOpenError;
  var ok = false;
  try {
    final uri = Uri.parse(url);
    final config = ref.read(appConfigProvider);
    final extra = hostsOf(<String>[
      config.webBaseUrl,
      config.trustGridinsoftUrl,
      config.trustTrustpilotUrl,
    ]);
    if (isAllowedExternalUri(uri, extraHosts: extra)) {
      ok = await ref.read(urlOpenerProvider)(uri);
    }
  } on Object {
    ok = false;
  }
  if (!ok) {
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }
}
