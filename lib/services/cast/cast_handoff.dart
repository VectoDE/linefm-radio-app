import 'dart:async';

import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';

/// Handover between local playback and cast, independent of Riverpod
/// and plugin (fake session in the test).
///
/// - Session is up: stop local playback (live radio: stop instead of pause)
///   and hand the chosen station including the current title to the device.
/// - While casting: if the user starts a station locally (play,
///   station switch, random), the start moves to the cast device.
/// - Title changes go to the device as metadata.
/// - Volume changes of the player go to the cast device.
/// - Session ends: it stays silent locally; the user restarts themselves.
class CastHandoff {
  CastHandoff({
    required this.service,
    required this.stopLocal,
    required this.activeStation,
    required this.currentTrack,
    double? initialVolume,
  }) : _volume = initialVolume;

  final CastService service;
  final Future<void> Function() stopLocal;
  final Station Function() activeStation;
  final Track? Function() currentTrack;

  bool _casting = false;
  bool _stopping = false;
  double? _volume;

  /// State of the cast session ([CastService.states]).
  void onCastState(CastState next) {
    final casting = next.isCasting;
    if (casting == _casting) return;
    _casting = casting;
    if (casting) {
      _handOver(activeStation());
    }
  }

  /// State of the local playback ([PlaybackService.stateStream]).
  void onLocalState(PlayerUiState next) {
    final previousVolume = _volume;
    _volume = next.volume;
    if (!_casting) return;
    if (previousVolume != null && previousVolume != next.volume) {
      unawaited(service.setVolume(next.volume));
    }
    if (_stopping) return;
    if (next.isPlaying || next.isBusy) {
      _handOver(next.station ?? activeStation());
    }
  }

  /// New title (or `null` if none is known).
  void onTrack(Track? track) {
    if (!_casting) return;
    unawaited(service.updateTrack(activeStation(), track));
  }

  void _handOver(Station station) {
    _stopping = true;
    unawaited(() async {
      try {
        await stopLocal();
      } on Object catch (e) {
        logError('Local playback not stopped', e);
      } finally {
        _stopping = false;
      }
    }());
    unawaited(service.cast(station, currentTrack()));
  }
}

/// Stream URL for the cast device: `stream_url` of the laut.fm API, fallback to
/// the station's fixed URL (same rules as locally: https only).
Future<Uri> resolveCastStreamUrl(LautApi api, Station station) async {
  try {
    final url = await api
        .streamUrl(station.slug)
        .timeout(const Duration(seconds: 4));
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
      return uri;
    }
  } on Object catch (e) {
    logError('stream_url for cast not determined, falling back', e);
  }
  return Uri.parse(station.fallbackStreamUrl);
}
