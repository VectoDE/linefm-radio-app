import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/features/legal/external_link.dart';
import 'package:linefm_radio/features/loader/made_by_credit.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

/// Build number, set by the CI via `--dart-define=APP_BUILD=<n>`.
const String appBuildNumber = String.fromEnvironment(
  'APP_BUILD',
  defaultValue: '1',
);

/// Version line: release version with build, locally "Development version"
/// with the short commit id.
String versionText(AppLocalizations l10n, AppConfig config) {
  if (config.isDevBuild) {
    final commit = config.appCommit.isEmpty ? '?' : config.appCommit;
    return l10n.aboutDevVersion(commit);
  }
  return l10n.aboutVersion(appBuildNumber, config.appVersion);
}

const String developerUrl = 'https://github.com/VectoDE';
const String websiteUrl = 'https://linefm.de';

/// "About" section at the end of the settings: version and build, the
/// credits in their exact wording, open-source licences and, when configured,
/// the trust links (Gridinsoft, "Rate LINEFM on Trustpilot" from
/// config/trustpilot.yaml) and, in the web version after consent, the
/// Trustpilot TrustBox.
/// Website, imprint and privacy sit in the settings footer below.
///
/// Credits: "Made by Tim Hauke with ♥", "Developed by Tim Hauke
/// for LineFM Studios" with a link to GitHub and "LINEFM and the app
/// belong to LineFM Studios."
class AboutSection extends ConsumerWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    final config = ref.watch(appConfigProvider);

    final trust = <({String label, String url})>[
      if (config.trustGridinsoftUrl.isNotEmpty)
        (label: l10n.trustGridinsoft, url: config.trustGridinsoftUrl),
      if (config.trustTrustpilotUrl.isNotEmpty)
        (label: l10n.trustTrustpilot, url: config.trustTrustpilotUrl),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: LinefmSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            headingLevel: 2,
            container: true,
            child: Text(
              l10n.settingAboutTitle,
              style: LinefmText.settingTitle.copyWith(color: c.text),
            ),
          ),
          const SizedBox(height: LinefmSpace.xs),
          // Own nodes: in one list item the lines would merge into one label.
          Semantics(
            container: true,
            child: Text(
              versionText(l10n, config),
              style: LinefmText.settingCopy.copyWith(color: c.muted),
            ),
          ),
          const SizedBox(height: LinefmSpace.lg),
          Semantics(container: true, child: const _MadeBy()),
          const SizedBox(height: LinefmSpace.lg),
          const _Developer(),
          const SizedBox(height: LinefmSpace.sm),
          _ButtonRow(
            label: l10n.aboutLicenses,
            onTap: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: versionText(l10n, config),
            ),
          ),
          if (trust.isNotEmpty) ...<Widget>[
            const SizedBox(height: LinefmSpace.md),
            Wrap(
              spacing: LinefmSpace.md,
              runSpacing: LinefmSpace.md,
              children: <Widget>[
                for (final t in trust)
                  OutlinedButton.icon(
                    onPressed: () => openExternalUrl(context, ref, t.url),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(t.label),
                  ),
              ],
            ),
          ],
          // Only after the separate consent; before it just the link above.
          if (ref.watch(trustpilotWidgetEnabledProvider) &&
              ref.watch(trustpilotConsentProvider) == true) ...<Widget>[
            const SizedBox(height: LinefmSpace.md),
            SizedBox(
              height: _trustBoxHeight,
              child: ref
                  .watch(trustpilotBridgeProvider)
                  .buildBox(
                    businessUnitId: config.trustpilotBusinessUnitId,
                    templateId: config.trustpilotTemplateId,
                    profileUrl: config.trustTrustpilotUrl,
                    locale: Localizations.localeOf(context).languageCode == 'de'
                        ? 'de-DE'
                        : 'en-US',
                    dark: Theme.of(context).brightness == Brightness.dark,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Height reserved for the TrustBox; the operator picks the template.
const double _trustBoxHeight = 150;

/// "Made by Tim Hauke with ♥" as on the loading screen, the name is a link.
class _MadeBy extends ConsumerWidget {
  const _MadeBy();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.linefm;
    return MadeByCredit(
      onAuthorTap: () => openExternalUrl(context, ref, developerUrl),
      style: LinefmText.listTitle.copyWith(
        color: c.muted,
        fontSize: LinefmType.bodyLarge,
      ),
      authorColor: c.text,
      heartColor: c.heart,
    );
  }
}

/// Developer credit with link and ownership notice.
class _Developer extends ConsumerWidget {
  const _Developer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SemanticFocus(
          builder: (_, focused, onFocus, child) => Semantics(
            container: true,
            link: true,
            linkUrl: Uri.parse(developerUrl),
            label: '${l10n.creditsDevelopedBy}. ${l10n.creditsDeveloperOpen}',
            excludeSemantics: true,
            onTap: () => openExternalUrl(context, ref, developerUrl),
            focusable: true,
            focused: focused,
            onFocus: onFocus,
            child: child,
          ),
          child: InkWell(
            onTap: () => openExternalUrl(context, ref, developerUrl),
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusLogo),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LinefmMetrics.minTarget,
              ),
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      l10n.creditsDevelopedBy,
                      style: LinefmText.listTitle.copyWith(
                        color: c.accent,
                        fontSize: LinefmType.bodyLarge,
                        decoration: TextDecoration.underline,
                        decorationColor: c.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: LinefmSpace.sm),
                  Icon(Icons.open_in_new, size: 16, color: c.muted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: LinefmSpace.xs),
        Text(
          l10n.creditsOwnership,
          style: LinefmText.listTitle.copyWith(
            color: c.muted,
            fontSize: LinefmType.caption,
          ),
        ),
      ],
    );
  }
}

/// Row that opens an in-app page (button role, chevron).
class _ButtonRow extends StatelessWidget {
  const _ButtonRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.linefm;
    return SemanticFocus(
      builder: (_, focused, onFocus, child) => Semantics(
        container: true,
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        focusable: true,
        focused: focused,
        onFocus: onFocus,
        child: child,
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LinefmMetrics.minTarget),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: LinefmText.listTitle.copyWith(color: c.text),
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
