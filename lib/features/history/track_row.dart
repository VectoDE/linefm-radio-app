import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:linefm_radio/ui/widgets/marquee_text.dart';
import 'package:material_ui/material_ui.dart';

/// Row for history and favorites (`.history-item` of the web app):
/// cover 40 dp, title and artist as marquee text, [meta] on the right (time,
/// LIVE) and [trailing] (heart, trash can). Minimum height 72 dp, divider
/// at the bottom. Height grows with large system fonts.
///
/// Screen reader: cover, title, artist and [meta] are merged into ONE node with
/// [semanticLabel]; [trailing] stays its own node.
class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.station,
    required this.title,
    required this.artist,
    required this.semanticLabel,
    this.coverUrl,
    this.meta,
    this.trailing,
    this.marquee = true,
    this.showDivider = true,
  });

  final Station station;
  final String title;
  final String artist;
  final String semanticLabel;
  final String? coverUrl;

  /// To the right of the text (e.g. time), purely visual.
  final Widget? meta;

  /// Action button at the far right (48 dp).
  final Widget? trailing;

  /// "Marquee" setting.
  final bool marquee;

  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = context.linefm;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider ? Border(bottom: BorderSide(color: c.line)) : null,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LinefmSpace.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  container: true,
                  label: semanticLabel,
                  excludeSemantics: true,
                  child: Row(
                    children: <Widget>[
                      CoverImage(station: station, url: coverUrl, size: 40),
                      const SizedBox(width: LinefmSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            MarqueeText(
                              title,
                              enabled: marquee,
                              style: LinefmText.listTitleStrong.copyWith(
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            MarqueeText(
                              artist,
                              enabled: marquee,
                              style: LinefmText.listMeta.copyWith(
                                color: c.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (meta != null) ...<Widget>[
                        const SizedBox(width: LinefmSpace.sm),
                        meta!,
                      ],
                    ],
                  ),
                ),
              ),
              if (trailing != null)
                trailing!
              else
                const SizedBox(width: LinefmSpace.xs),
            ],
          ),
        ),
      ),
    );
  }
}
