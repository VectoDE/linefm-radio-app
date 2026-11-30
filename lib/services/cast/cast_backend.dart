import 'dart:async';

import 'package:linefm_radio/services/cast/cast_service.dart';

/// Connection phase of the cast session.
enum CastLink { disconnected, connecting, connected, disconnecting }

/// State of the session including the device (only for a connected/connecting session).
class CastLinkState {
  const CastLinkState(this.link, [this.device]);

  static const CastLinkState none = CastLinkState(CastLink.disconnected);

  final CastLink link;
  final CastDevice? device;

  @override
  bool operator ==(Object other) =>
      other is CastLinkState && other.link == link && other.device == device;

  @override
  int get hashCode => Object.hash(link, device);
}

/// Medium playing on the cast device: MP3 live stream with metadata.
class CastMedia {
  const CastMedia({
    required this.streamUrl,
    required this.title,
    required this.artist,
    required this.stationName,
    this.imageUrl,
  });

  final Uri streamUrl;
  final String title;
  final String artist;
  final String stationName;
  final Uri? imageUrl;

  @override
  bool operator ==(Object other) =>
      other is CastMedia &&
      other.streamUrl == streamUrl &&
      other.title == title &&
      other.artist == artist &&
      other.stationName == stationName &&
      other.imageUrl == imageUrl;

  @override
  int get hashCode =>
      Object.hash(streamUrl, title, artist, stationName, imageUrl);

  @override
  String toString() => 'CastMedia($artist - $title @ $stationName)';
}

/// Thin layer over the cast plugin. Separates the logic ([ChromeCastService])
/// from the plugin so it is testable without a device.
abstract interface class CastBackend {
  List<CastDevice> get devices;

  Stream<List<CastDevice>> get devicesStream;

  CastLinkState get link;

  Stream<CastLinkState> get linkStream;

  /// [activeScan]: active search while the device dialog is open
  /// (otherwise Android only searches passively).
  Future<void> startDiscovery({bool activeScan = false});

  Future<void> stopDiscovery();

  /// `false` if the session could not be started.
  Future<bool> startSession(CastDevice device);

  Future<void> endSession();

  /// Loads [media] as a live stream onto the Default Media Receiver and starts.
  Future<void> load(CastMedia media);

  /// Stops the loaded medium (the session stays).
  Future<void> stopMedia();

  /// Volume of the cast device, 0.0 to 1.0.
  void setVolume(double volume);

  Future<void> dispose();
}

/// Set at start (`initCast`); `null` on platforms without cast, without
/// Google Play Services or if the initialization fails.
CastBackend? castBackend;
