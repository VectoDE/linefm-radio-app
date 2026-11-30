import 'dart:async';

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
import 'package:material_ui/material_ui.dart';

/// Dimensions of the custom title bar.
abstract final class TitleBarMetrics {
  /// Windows and Linux: 40 dp. Fits the 8 dp grid (5 x 8), is exactly half
  /// the app header (80) and as tall as the bars of Windows 11 apps with a
  /// custom bar (Terminal, Edge: 40 at 100 %). The system bar at 32 would
  /// squeeze the logo and wordmark too tightly.
  static const double height = 40;

  /// macOS: 28 pt, the height of the system bar. Only then are the native
  /// traffic lights (placed by the system) vertically centred in the bar.
  static const double heightMacos = 28;

  /// Button width as on Windows 11 (46 x height).
  static const double buttonWidth = 46;

  /// macOS: space for the traffic lights on the left (3 x 12 + 2 x 8 gap +
  /// 20 margin + 6 spare), followed by the logo and name.
  static const double macosTrafficLightInset = 78;

  /// Logo: 20 dp, radius like the app's station logos.
  static const double logoSize = 20;

  /// Windows 11: close hover.
  static const Color closeHover = Color(0xFFC42B1C);

  /// Windows 11: close pressed (90 % opacity).
  static const Color closePressed = Color(0xE6C42B1C);

  /// Foreground on [closeHover] (5.66:1).
  static const Color onClose = Color(0xFFFFFFFF);

  static double heightFor(CaptionStyle style) => switch (style) {
    CaptionStyle.none => 0,
    CaptionStyle.buttons => height,
    CaptionStyle.macos => heightMacos,
  };
}

/// Brand asset for the logo: the same motif as the app icon in the taskbar
/// and dock (`tool/generate_icons.sh` generates it from the same source), so
/// no new motif.
const String titleBarLogoAsset = 'assets/images/stations/main.png';

/// Custom window title bar of the desktop app: logo, name in the brand
/// typeface, colours from the tokens (dark and light), the same surface as
/// the header below (`background`, no line in between).
///
/// Windows and Linux: minimise, maximise/restore, close on the right. macOS:
/// only logo and name, to the right of the native traffic lights.
///
/// The whole bar except the buttons drags the window; double-click and
/// right-click as in the system bar ([WindowCaptionControls.dragArea]).
class DesktopTitleBar extends StatelessWidget {
  const DesktopTitleBar({
    super.key,
    required this.controls,
    required this.state,
  });

  final WindowCaptionControls controls;
  final WindowFrameState state;

  @override
  Widget build(BuildContext context) {
    final style = controls.style;
    if (style == CaptionStyle.none || state.fullScreen) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    final macos = style == CaptionStyle.macos;
    // Inactive window: name and icons dimmed as in the system bar; `muted`
    // keeps AA (5.66:1 dark, 6.26:1 light).
    final primary = state.active ? c.text : c.muted;

    final Widget brand = ExcludeSemantics(
      // The screen reader already announces the window title from the system.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusLogo),
            child: Opacity(
              opacity: state.active ? 1 : 0.6,
              child: Image.asset(
                titleBarLogoAsset,
                width: TitleBarMetrics.logoSize,
                height: TitleBarMetrics.logoSize,
                // Decode to the target size up front: sharp instead of scaled
                // down from 600 px, and small in memory.
                cacheWidth:
                    (TitleBarMetrics.logoSize *
                            MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: l10n.brandName),
                  const TextSpan(text: ' '),
                  TextSpan(
                    text: l10n.windowTitleProduct.toUpperCase(),
                    style: TextStyle(color: c.muted),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: LinefmText.nav.copyWith(color: primary, height: 1),
            ),
          ),
        ],
      ),
    );

    final Widget dragArea = controls.dragArea(
      SizedBox.expand(
        child: Padding(
          padding: EdgeInsets.only(
            left: macos ? TitleBarMetrics.macosTrafficLightInset : 16,
            right: 16,
          ),
          child: Align(alignment: Alignment.centerLeft, child: brand),
        ),
      ),
    );

    // The bar sits above the navigator, so there is no Material above it:
    // without its own Material, Flutter draws text with a yellow warning
    // underline.
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        height: TitleBarMetrics.heightFor(style),
        child: ColoredBox(
          color: c.background,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: dragArea),
              if (!macos) ...<Widget>[
                CaptionButton(
                  kind: CaptionButtonKind.minimize,
                  label: l10n.windowMinimize,
                  active: state.active,
                  onPressed: () => unawaited(controls.minimize()),
                ),
                controls.maximizeButtonArea(
                  CaptionButton(
                    kind: state.maximized
                        ? CaptionButtonKind.restore
                        : CaptionButtonKind.maximize,
                    label: state.maximized
                        ? l10n.windowRestore
                        : l10n.windowMaximize,
                    active: state.active,
                    onPressed: () => unawaited(controls.toggleMaximize()),
                  ),
                ),
                CaptionButton(
                  kind: CaptionButtonKind.close,
                  label: l10n.windowClose,
                  active: state.active,
                  onPressed: () => unawaited(controls.close()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum CaptionButtonKind { minimize, maximize, restore, close }

/// Title bar button (46 x 40 as on Windows 11). States: normal, hover
/// (foreground 8 %), pressed (12 %), keyboard focus (inner focus ring),
/// inactive window (icon `muted`). Close turns red with a white icon on hover
/// and press, as on Windows.
class CaptionButton extends StatefulWidget {
  const CaptionButton({
    super.key,
    required this.kind,
    required this.label,
    required this.onPressed,
    this.active = true,
  });

  final CaptionButtonKind kind;

  /// Name for screen readers and the tooltip (ARB, follows the app language).
  final String label;
  final VoidCallback onPressed;
  final bool active;

  @override
  State<CaptionButton> createState() => _CaptionButtonState();
}

class _CaptionButtonState extends State<CaptionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.linefm;
    final close = widget.kind == CaptionButtonKind.close;
    final base = widget.active ? c.text : c.muted;

    final Color background;
    final Color foreground;
    if (close && (_hovered || _pressed)) {
      background = _pressed
          ? TitleBarMetrics.closePressed
          : TitleBarMetrics.closeHover;
      foreground = TitleBarMetrics.onClose;
    } else if (_pressed) {
      background = c.text.withValues(alpha: 0.12);
      foreground = base;
    } else if (_hovered) {
      background = c.text.withValues(alpha: 0.08);
      foreground = c.text;
    } else {
      background = const Color(0x00000000);
      foreground = base;
    }

    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: QuietTooltip(
        message: widget.label,
        child: FocusRing(
          // Drawn inside: at the top window edge it would otherwise be
          // clipped.
          offset: -3,
          borderRadius: 5,
          child: FocusableActionDetector(
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed();
                  return null;
                },
              ),
            },
            child: MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: Listener(
                onPointerDown: (event) {
                  if (event.buttons == kPrimaryButton) {
                    setState(() => _pressed = true);
                  }
                },
                onPointerUp: (_) => setState(() => _pressed = false),
                onPointerCancel: (_) => setState(() => _pressed = false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onPressed,
                  excludeFromSemantics: true,
                  child: SizedBox(
                    width: TitleBarMetrics.buttonWidth,
                    child: ColoredBox(
                      color: background,
                      child: Center(
                        child: CustomPaint(
                          size: const Size.square(10),
                          painter: CaptionGlyphPainter(
                            widget.kind,
                            foreground,
                            MediaQuery.devicePixelRatioOf(context),
                          ),
                        ),
                      ),
                    ),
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

/// Draws the icons like Segoe Fluent (Windows 11): 10 x 10, 1 px line,
/// aligned to device pixels so they stay sharp at 100 % and 150 %.
class CaptionGlyphPainter extends CustomPainter {
  CaptionGlyphPainter(this.kind, this.color, this.devicePixelRatio);

  final CaptionButtonKind kind;
  final Color color;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    // A line of whole device pixels, centred on a pixel.
    final px = 1 / devicePixelRatio;
    final stroke = devicePixelRatio.round().clamp(1, 4) * px;
    final half = stroke / 2;
    double snap(double v) => (v / px).round() * px + half;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..isAntiAlias = true;
    final s = size.width;
    switch (kind) {
      case CaptionButtonKind.minimize:
        final y = snap(s / 2);
        canvas.drawLine(Offset(0, y), Offset(s, y), paint);
      case CaptionButtonKind.maximize:
        canvas.drawRRect(
          RRect.fromLTRBR(
            snap(0),
            snap(0),
            snap(s) - stroke,
            snap(s) - stroke,
            const Radius.circular(1.5),
          ),
          paint,
        );
      case CaptionButtonKind.restore:
        final o = (s * 0.2 / px).round() * px;
        // Front window at the bottom left.
        canvas.drawRRect(
          RRect.fromLTRBR(
            snap(0),
            snap(o),
            snap(s - o) - stroke,
            snap(s) - stroke,
            const Radius.circular(1.5),
          ),
          paint,
        );
        // Back window: only the top and right edges are visible.
        final back = Path()
          ..moveTo(snap(o), snap(o) - stroke)
          ..lineTo(snap(o), snap(1.5))
          ..quadraticBezierTo(snap(o), snap(0), snap(o + 1.5), snap(0))
          ..lineTo(snap(s - 1.5) - stroke, snap(0))
          ..quadraticBezierTo(
            snap(s) - stroke,
            snap(0),
            snap(s) - stroke,
            snap(1.5),
          )
          ..lineTo(snap(s) - stroke, snap(s - o) - stroke)
          ..lineTo(snap(s - o), snap(s - o) - stroke);
        canvas.drawPath(back, paint);
      case CaptionButtonKind.close:
        canvas
          ..drawLine(Offset.zero, Offset(s, s), paint)
          ..drawLine(Offset(s, 0), Offset(0, s), paint);
    }
  }

  @override
  bool shouldRepaint(CaptionGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.devicePixelRatio != devicePixelRatio;
}
