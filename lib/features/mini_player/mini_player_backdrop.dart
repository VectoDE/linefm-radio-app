part of 'mini_player.dart';

/// Blurred, darkened cover (blur 22, brightness .58) with the two
/// gradients of the web app; without a cover only the gradient in the station colour.
class _MiniBackdrop extends StatelessWidget {
  const _MiniBackdrop({
    required this.color,
    required this.coverUrl,
    required this.base,
    required this.veil,
  });

  final Color color;
  final String? coverUrl;

  /// Base surface from the theme (`miniPlayerBg`).
  final Color base;

  /// Colour of the veil over the cover (page background of the theme).
  final Color veil;

  static const Alignment _from = Alignment(-0.966, -0.259);
  static const Alignment _to = Alignment(0.966, 0.259);

  @override
  Widget build(BuildContext context) {
    final cover = coverUrl;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(color: base),
        if (cover != null && cover.isNotEmpty) ...<Widget>[
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: 22,
              sigmaY: 22,
              tileMode: TileMode.mirror,
            ),
            child: Image(
              image: ResizeImage.resizeIfNeeded(
                120,
                null,
                CoverImage.providerFor(cover),
              ),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: _from,
                end: _to,
                colors: <Color>[
                  veil.withValues(alpha: 0.62),
                  veil.withValues(alpha: 0.76),
                ],
              ),
            ),
          ),
        ] else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: _from,
                end: _to,
                colors: <Color>[
                  color.withValues(alpha: MiniPlayerContrast.leftStrength),
                  LinefmPalette.clearBlack,
                ],
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: _from,
              end: _to,
              colors: <Color>[
                LinefmPalette.clearBlack,
                color.withValues(alpha: 0.28),
                color.withValues(alpha: 0.82),
              ],
              stops: MiniPlayerContrast.rightStops,
            ),
          ),
        ),
      ],
    );
  }
}

/// Remaining sleep timer time ("12 min left"), as long as one is running and the
/// end is known. Updates every 15 s, screen readers get a
/// live region.
class _SleepRemaining extends ConsumerStatefulWidget {
  const _SleepRemaining({required this.color});

  final Color color;

  @override
  ConsumerState<_SleepRemaining> createState() => _SleepRemainingState();
}

class _SleepRemainingState extends ConsumerState<_SleepRemaining> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final endsAt = ref.watch(sleepTimerProvider.select((s) => s.endsAt));
    final active = ref.watch(sleepTimerProvider.select((s) => s.isActive));
    if (!active || endsAt == null) return const SizedBox.shrink();
    final left = endsAt.difference(ref.read(clockProvider).now());
    if (left.isNegative || left == Duration.zero) {
      return const SizedBox.shrink();
    }
    final minutes = (left.inSeconds / 60).ceil();
    final text = AppLocalizations.of(context).sleepRemainingShort(minutes);
    return Padding(
      padding: const EdgeInsets.only(top: LinefmSpace.xs),
      child: Semantics(
        liveRegion: true,
        label: text,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FaIcon(FontAwesomeIcons.moon, size: 10, color: widget.color),
            const SizedBox(width: LinefmSpace.sm),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LinefmText.time.copyWith(color: widget.color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gradient and contrast rules of the mini player, also for tests.
abstract final class MiniPlayerContrast {
  /// Opacity of the station colour at the left edge (without a cover).
  static const double leftStrength = 0.45;

  /// Stops of the station colour towards the right: 0, 28 % and 82 % opacity. It
  /// starts only behind the text area.
  static const List<double> rightStops = <double>[0.34, 0.64, 1];

  /// Share of the width over which title and artist run.
  static const double textStart = 0.22;
  static const double textEnd = 0.70;

  /// Veil over the cover (smallest opacity).
  static const double coverVeil = 0.62;

  static double _overlay(double u) {
    if (u <= rightStops[0]) return 0;
    if (u <= rightStops[1]) {
      return 0.28 * (u - rightStops[0]) / (rightStops[1] - rightStops[0]);
    }
    return 0.28 + 0.54 * (u - rightStops[1]) / (rightStops[2] - rightStops[1]);
  }

  /// Surface without a cover at position [u] (0 left, 1 right).
  static Color backgroundAt(
    double u, {
    required Color station,
    required Color base,
  }) => Color.alphaBlend(
    station.withValues(alpha: _overlay(u)),
    Color.alphaBlend(station.withValues(alpha: (1 - u) * leftStrength), base),
  );

  /// Share of the width from which the buttons sit.
  static const double buttonsStart = 0.72;

  /// Backgrounds under the buttons.
  static List<Color> buttonBackgrounds(Color station, Color base) => <Color>[
    for (var u = buttonsStart; u <= 1 + 1e-9; u += 0.04)
      backgroundAt(u, station: station, base: base),
  ];

  /// Button colour: [Contrast.paper] or [Contrast.ink], whichever
  /// has more contrast on the worst background under the buttons.
  static Color buttonColor(Color station, Color base) {
    final bgs = buttonBackgrounds(station, base);
    double worst(Color fg) =>
        bgs.map((b) => Contrast.ratio(fg, b)).reduce(math.min);
    return worst(Contrast.paper) >= worst(Contrast.ink)
        ? Contrast.paper
        : Contrast.ink;
  }

  /// Backgrounds under the text, sampled from left to right.
  static List<Color> textBackgrounds({
    required Color station,
    required Color base,
    required Color background,
    required bool hasCover,
  }) {
    if (hasCover) {
      // Unknown image: black and white as extremes under the veil.
      return <Color>[
        for (final under in const <Color>[Color(0xFF000000), Color(0xFFFFFFFF)])
          Color.alphaBlend(background.withValues(alpha: coverVeil), under),
      ];
    }
    return <Color>[
      for (var u = textStart; u <= textEnd + 1e-9; u += 0.04)
        backgroundAt(u, station: station, base: base),
    ];
  }

  /// Worst background for the theme text colour.
  static Color worstTextBackground({
    required Color station,
    required Color base,
    required Color background,
    required bool hasCover,
    Color? text,
  }) {
    final all = textBackgrounds(
      station: station,
      base: base,
      background: background,
      hasCover: hasCover,
    );
    final fg = text ?? _farthest(all);
    all.sort((a, b) => Contrast.ratio(fg, a).compareTo(Contrast.ratio(fg, b)));
    return all.first;
  }

  static Color _farthest(List<Color> bgs) =>
      bgs.first.computeLuminance() > 0.18 ? Contrast.ink : Contrast.paper;

  /// [text] with [alpha], as long as it reaches 4.5:1 on [worst], otherwise
  /// gradually more opaque up to fully opaque.
  static Color secondary(Color text, Color worst, double alpha) {
    for (var a = alpha; a < 1; a += 0.04) {
      final c = text.withValues(alpha: a);
      if (Contrast.ratioOver(c, worst) >= Contrast.aaText) return c;
    }
    return text;
  }
}
