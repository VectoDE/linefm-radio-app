import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/features/consent/cast_consent.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/cast/browser_cast.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';
import 'package:linefm_radio/ui/theme/station_style.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/linefm_sheet.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

/// Cast button in the player (slot from P13). Appears only if cast is available
/// and devices were found (or casting is already running). On web and
/// desktop the service never reports `available`, so the slot stays empty.
///
/// The search runs as long as the button is in the tree and ends afterwards (except
/// during an active transmission); this saves battery.
///
/// The Google Cast SDK starts only on the first tap on the button:
/// before that Android/iOS show a plain cast button, and no
/// request goes to Google. Only afterwards does the app search for devices.
///
/// Web (Chromium browsers): before the Google Cast script is loaded for the first time,
/// a dialog asks for consent (web/cast.js). Without agreement it stays
/// at the plain button, and nothing is loaded from Google. The device selection
/// is then shown by the browser itself.
class CastButton extends ConsumerStatefulWidget {
  const CastButton({super.key});

  @override
  ConsumerState<CastButton> createState() => _CastButtonState();
}

class _CastButtonState extends ConsumerState<CastButton> {
  CastService? _service;

  bool _activating = false;

  /// Platform with cast support, SDK not started yet (and
  /// no already started service, e.g. passed in tests).
  bool get _dormant =>
      castBackend == null &&
      (castPlatformSupported() ||
          ref.read(browserCastBridgeProvider).supported) &&
      !_initialized &&
      ref.read(castServiceProvider) is NoopCastService;

  /// SDK start already attempted in this button.
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    if (_dormant) return;
    _service = ref.read(castServiceProvider);
    unawaited(_service!.startDiscovery());
  }

  /// First tap: start the SDK, recreate the service, then the sheet.
  Future<void> _activate() async {
    if (_activating) return;
    if (!await _ensureWebConsent()) return;
    if (!mounted) return;
    setState(() => _activating = true);
    try {
      await initCast();
    } on Object catch (e) {
      logError('Cast start failed', e);
    }
    if (!mounted) return;
    _initialized = true;
    ref.invalidate(castServiceProvider);
    _service = ref.read(castServiceProvider);
    setState(() => _activating = false);
    if (castBackend == null) {
      // No SDK (e.g. Android without Google Play services): say why instead
      // of an empty device sheet; the button hides afterwards.
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).castUnavailable)),
      );
      return;
    }
    await _openSheet();
  }

  /// Web: asks for consent before Google's Cast script may load. `true` when
  /// allowed (now or earlier); always `true` outside the web version.
  Future<bool> _ensureWebConsent() async {
    if (!ref.read(browserCastBridgeProvider).supported) return true;
    if (ref.read(castConsentProvider) == true) return true;
    final allowed = await showCastConsentDialog(context);
    if (allowed == null || !mounted) return false;
    ref.read(castConsentProvider.notifier).set(value: allowed);
    return allowed;
  }

  /// Web: the browser shows its own device picker. Tapping the button opens
  /// it right away (fresh user gesture), no sheet in between.
  bool _browserPicker(CastState state) =>
      !state.isCasting &&
      !state.connecting &&
      state.devices.length == 1 &&
      state.devices.first.id == browserPickerDeviceId;

  @override
  void dispose() {
    final service = _service;
    if (service != null && !service.state.isCasting) {
      unawaited(service.stopDiscovery());
    }
    super.dispose();
  }

  Future<void> _openSheet() async {
    final service = ref.read(castServiceProvider);
    unawaited(service.startDiscovery(activeScan: true));
    await showLinefmSheet(
      context,
      label: AppLocalizations.of(context).castButton,
      builder: (_) => const CastSheet(),
    );
    // End the active search, the passive one continues as long as the button exists.
    if (mounted) unawaited(service.startDiscovery());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_dormant) {
      return _button(
        label: l10n.castButton,
        active: false,
        onTap: _activating ? null : () => unawaited(_activate()),
      );
    }
    final state = ref.watch(castProvider).value;
    if (state == null ||
        !state.available ||
        (state.devices.isEmpty && !state.isCasting && !state.connecting)) {
      return const SizedBox.shrink();
    }
    final active = state.isCasting;
    final label = active
        ? l10n.castConnectedTo(state.connectedDevice!.name)
        : l10n.castButton;
    if (_browserPicker(state)) {
      final service = ref.read(castServiceProvider);
      return _button(
        label: label,
        active: false,
        onTap: () => unawaited(service.connect(state.devices.first)),
      );
    }
    return _button(label: label, active: active, onTap: _openSheet);
  }

  Widget _button({
    required String label,
    required bool active,
    required VoidCallback? onTap,
  }) {
    final colors = context.linefm;
    final station = ref.watch(activeStationProvider);
    final color = StationStyle.onPlayerBody(
      station.color,
      colors,
      Theme.of(context).brightness,
    );
    // QuietTooltip instead of Tooltip: no orphaned aria-owns link in
    // the web (see QuietTooltip), the button itself carries the label.
    return QuietTooltip(
      message: label,
      child: SemanticFocus(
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
        child: FocusRing(
          shape: BoxShape.circle,
          borderRadius: LinefmMetrics.minTarget / 2,
          child: SizedBox.square(
            dimension: LinefmMetrics.minTarget,
            child: InkResponse(
              onTap: onTap,
              radius: LinefmMetrics.minTarget / 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.32)),
                ),
                child: Center(
                  child: Icon(
                    active ? Icons.cast_connected : Icons.cast,
                    size: 20,
                    color: color,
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

/// Content of the device sheet: device list, during an active transmission the
/// connected device with "Stop casting".
class CastSheet extends ConsumerWidget {
  const CastSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(castServiceProvider);
    final state = ref.watch(castProvider).value ?? service.state;

    void close() => Navigator.of(context).pop();

    final rows = <Widget>[];
    if (state.isCasting) {
      rows
        ..add(
          _SheetRow(
            icon: Icons.cast_connected,
            label: l10n.castConnectedTo(state.connectedDevice!.name),
          ),
        )
        ..add(
          _SheetRow(
            icon: Icons.close,
            label: l10n.castDisconnect,
            onTap: () {
              close();
              unawaited(service.disconnect());
            },
          ),
        );
    } else if (state.devices.isEmpty) {
      rows.add(
        _SheetRow(
          icon: Icons.search,
          label: state.connecting ? l10n.castSearching : l10n.castNoDevices,
        ),
      );
    } else {
      for (final device in state.devices) {
        rows.add(
          _SheetRow(
            icon: Icons.cast,
            label: device.id == browserPickerDeviceId
                ? l10n.castChooseDevice
                : device.name,
            onTap: () {
              close();
              unawaited(service.connect(device));
            },
          ),
        );
      }
    }

    return LinefmSheetBody(title: l10n.castButton, rows: rows);
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      LinefmSheetRow(leading: Icon(icon, size: 22), label: label, onTap: onTap);
}
