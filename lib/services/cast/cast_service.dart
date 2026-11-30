import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_backend_stub.dart'
    if (dart.library.io) 'package:linefm_radio/services/cast/cast_backend_plugin.dart';

class CastDevice {
  const CastDevice({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) => other is CastDevice && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class CastState {
  const CastState({
    this.available = false,
    this.devices = const <CastDevice>[],
    this.connectedDevice,
    this.connecting = false,
    this.station,
  });

  /// false on platforms without cast and without Google Play Services.
  final bool available;
  final List<CastDevice> devices;
  final CastDevice? connectedDevice;

  /// Session is currently being established.
  final bool connecting;

  /// Station currently playing on the device (handed over and not stopped).
  final Station? station;

  bool get isCasting => connectedDevice != null;

  /// A station is playing on the device (the player shows "Stop").
  bool get isPlayingMedia => isCasting && station != null;

  @override
  bool operator ==(Object other) =>
      other is CastState &&
      other.available == available &&
      other.connectedDevice == connectedDevice &&
      other.connecting == connecting &&
      other.station == station &&
      _sameDevices(other.devices, devices);

  @override
  int get hashCode => Object.hash(
    available,
    connectedDevice,
    connecting,
    station,
    devices.length,
  );

  static bool _sameDevices(List<CastDevice> a, List<CastDevice> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i] || a[i].name != b[i].name) return false;
    }
    return true;
  }
}

/// Chromecast (spec 2.2). Implementation: `ChromeCastService`.
abstract interface class CastService {
  CastState get state;

  /// Delivers the current state first on subscribe.
  Stream<CastState> get states;

  /// [activeScan]: active search while the device dialog is open.
  Future<void> startDiscovery({bool activeScan = false});

  Future<void> stopDiscovery();

  /// Establishes the session to the device. The handover of the playback is triggered by
  /// the state change (see `CastHandoff`).
  Future<void> connect(CastDevice device);

  Future<void> disconnect();

  /// Hands the stream over to the cast session.
  Future<void> cast(Station station, Track? track);

  /// Updates title/artist/cover (title change) without switching
  /// the station.
  Future<void> updateTrack(Station station, Track? track);

  /// Stops the playback on the device; the session stays.
  Future<void> stopMedia();

  /// Volume of the cast device, 0.0 to 1.0.
  Future<void> setVolume(double volume);

  Future<void> dispose();
}

class NoopCastService implements CastService {
  const NoopCastService();

  @override
  CastState get state => const CastState();

  @override
  Stream<CastState> get states => Stream<CastState>.value(const CastState());

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<void> connect(CastDevice device) async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> cast(Station station, Track? track) async {}

  @override
  Future<void> updateTrack(Station station, Track? track) async {}

  @override
  Future<void> stopMedia() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {}
}

/// Starts the cast SDK, only on the first tap on the cast button,
/// not at app start: before that the SDK sends nothing to Google. Without
/// cast support (web, desktop, missing Google Play Services)
/// [castBackend] stays `null`. Repeated calls share one start.
Future<void> initCast() => _castInit ??= () async {
  castBackend = await castBackendFactory();
}();

/// Creates the backend on the first tap; tests set a fake.
@visibleForTesting
Future<CastBackend?> Function() castBackendFactory = createPluginBackend;

Future<void>? _castInit;

/// Android and iOS (not web): platforms on which cast can work.
bool castPlatformSupported() =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Only for tests: reset the start state.
@visibleForTesting
void resetCastInitForTest() => _castInit = null;
