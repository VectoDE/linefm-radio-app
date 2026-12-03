import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/legal/external_link.dart';
import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/breakpoints.dart';
import 'package:linefm_radio/ui/theme/page_insets.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/section_heading.dart';
import 'package:linefm_radio/ui/widgets/television_scroll.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the legal notice or privacy policy as its own screen (offline from the
/// assets).
Future<void> openLegal(BuildContext context, LegalKind kind) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => LegalScreen(kind: kind)));

/// Shows the legal notice or privacy policy from `assets/legal/<language>/*.json`.
///
/// Blocks with `requires` appear only if the provider is active in the
/// build configuration. Open placeholders (`{{BETREIBER_NAME}}`)
/// are highlighted in colour until the operator data is filled in.
class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key, required this.kind});

  final LegalKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = legalLanguageFor(Localizations.localeOf(context));
    final doc = ref.watch(legalDocumentProvider((kind: kind, lang: lang)));
    final config = ref.watch(appConfigProvider);
    final platform = ref.watch(platformInfoProvider);
    final title = kind == LegalKind.imprint
        ? l10n.legalImprintTitle
        : l10n.legalPrivacyTitle;

    // Own page: mark as main content (landmark).
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.main,
      child: Scaffold(
        appBar: AppBar(
          actions: <Widget>[
            if (!platform.isWeb)
              IconButton(
                tooltip: l10n.legalOpenInBrowser,
                icon: const Icon(Icons.open_in_new),
                onPressed: () => openExternalUrl(
                  context,
                  ref,
                  _webUrl(config.webBaseUrl, kind, lang),
                ),
              ),
          ],
        ),
        body: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          namesRoute: true,
          label: title,
          child: doc.when(
            data: (d) =>
                LegalBody(document: d, providers: activeLegalProviders(config)),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(
              child: Padding(
                padding: const EdgeInsets.all(LinefmSpace.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(l10n.legalLoadError, textAlign: TextAlign.center),
                    const SizedBox(height: LinefmSpace.lg),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(
                        legalDocumentProvider((kind: kind, lang: lang)),
                      ),
                      child: Text(l10n.actionRetry),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Address of the static web page (`tool/gen_legal_html.dart`): German
  /// under `/<kind>/`, English under `/<kind>/en/`.
  static String _webUrl(String base, LegalKind kind, String lang) {
    final root = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    return '$root/${kind.webPath}/${lang == 'de' ? '' : 'en/'}';
  }
}

/// Renders the visible blocks of a [LegalDocument].
class LegalBody extends ConsumerWidget {
  const LegalBody({super.key, required this.document, required this.providers});

  final LegalDocument document;
  final Set<String> providers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    final width = MediaQuery.sizeOf(context).width;
    final compact = WindowClass.fromWidth(width) == WindowClass.compact;
    final blocks = document.visibleFor(providers);

    final television = ref.watch(platformInfoProvider).isTelevision;
    Widget scroll(ScrollController? controller) => SelectionArea(
      child: LayoutBuilder(
        builder: (context, box) => ListView(
          controller: controller,
          padding: PageInsets.horizontal(
            context,
            box.maxWidth,
            maxWidth: PageInsets.readingWidth,
          ).copyWith(top: LinefmSpace.sm, bottom: 48),
          children: <Widget>[
            for (final b in blocks) _block(context, ref, b, compact: compact),
            if (document.updated.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: LinefmSpace.xl),
                child: Text(
                  l10n.legalUpdated(
                    formatLegalDate(document.updated, l10n.localeName),
                  ),
                  style: LinefmText.listMeta.copyWith(color: c.muted),
                ),
              ),
          ],
        ),
      ),
    );
    return television
        ? TelevisionScroll(builder: (_, controller) => scroll(controller))
        : scroll(null);
  }

  Widget _block(
    BuildContext context,
    WidgetRef ref,
    LegalBlock b, {
    required bool compact,
  }) {
    final c = context.linefm;
    final body = LinefmText.listTitle.copyWith(
      color: c.text,
      fontSize: LinefmType.bodyLarge,
      height: 1.65,
    );
    switch (b.type) {
      case LegalBlockType.h1:
        return SectionHeading(
          b.text,
          padding: const EdgeInsets.only(
            top: LinefmSpace.sm,
            bottom: LinefmSpace.lg,
          ),
          style: TextStyle(
            fontSize: compact ? LinefmType.bodyLarge : LinefmType.heading,
          ),
        );
      case LegalBlockType.h2:
        return Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.only(top: 28, bottom: LinefmSpace.sm),
            child: Text(
              b.text,
              style: LinefmText.settingTitle.copyWith(
                color: c.text,
                fontSize: LinefmType.bodyLarge,
              ),
            ),
          ),
        );
      case LegalBlockType.p:
        return Padding(
          padding: const EdgeInsets.only(bottom: LinefmSpace.lg),
          child: Text.rich(legalSpans(b.text, body, context)),
        );
      case LegalBlockType.ul:
        return Padding(
          padding: const EdgeInsets.only(bottom: LinefmSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final item in b.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: LinefmSpace.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(
                          left: LinefmSpace.xs,
                          right: LinefmSpace.md,
                        ),
                        child: Text('•', style: body),
                      ),
                      Expanded(
                        child: Text.rich(legalSpans(item, body, context)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      case LegalBlockType.link:
        return _LinkBlock(
          text: b.text,
          target: b.url,
          mail: false,
          style: body,
        );
      case LegalBlockType.mail:
        return _LinkBlock(
          text: b.text,
          target: b.address.isEmpty ? b.text : b.address,
          mail: true,
          style: body,
        );
    }
  }
}

final RegExp _placeholder = RegExp(r'\{\{(\w+)\}\}');

/// Text with highlighted open placeholders.
InlineSpan legalSpans(String text, TextStyle style, BuildContext context) {
  final c = context.linefm;
  final ph = style.copyWith(
    color: c.heart,
    fontWeight: FontWeight.w600,
    backgroundColor: c.heart.withValues(alpha: 0.10),
  );
  final spans = <InlineSpan>[];
  var last = 0;
  for (final m in _placeholder.allMatches(text)) {
    if (m.start > last) {
      spans.add(TextSpan(text: text.substring(last, m.start)));
    }
    spans.add(TextSpan(text: m.group(0), style: ph));
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return TextSpan(style: style, children: spans);
}

class _LinkBlock extends ConsumerWidget {
  const _LinkBlock({
    required this.text,
    required this.target,
    required this.mail,
    required this.style,
  });

  final String text;
  final String target;
  final bool mail;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.linefm;
    // With an open placeholder no link, only highlighted text.
    if (_placeholder.hasMatch(target) || _placeholder.hasMatch(text)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: LinefmSpace.lg),
        child: Text.rich(legalSpans(text, style, context)),
      );
    }
    final uri = mail ? 'mailto:$target' : target;
    return Padding(
      padding: const EdgeInsets.only(bottom: LinefmSpace.lg),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          link: true,
          child: InkWell(
            onTap: () => openExternalUrl(context, ref, uri),
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusLogo),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LinefmMetrics.minTarget,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Text(
                  text,
                  style: style.copyWith(
                    color: c.accent,
                    decoration: TextDecoration.underline,
                    decorationColor: c.accent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Date of the legal texts (`2026-11-18` in the JSON) formatted
/// by language: German "18. November 2026", English "November 18, 2026".
/// Unreadable values stay unchanged.
String formatLegalDate(String raw, String localeName) {
  final date = DateTime.tryParse(raw);
  if (date == null) return raw;
  return DateFormat.yMMMMd(localeName).format(date);
}
