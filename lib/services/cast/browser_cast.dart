import 'dart:async';

import 'package:linefm_radio/services/cast/browser_cast_api.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';

export 'package:linefm_radio/services/cast/browser_cast_api.dart';

/// Placeholder device in the web version: the browser shows its own device
/// picker, so the app never sees a device list. Present while the SDK reports
/// devices in reach.
const String browserPickerDeviceId = 'browser-cast-picker';

const CastDevice browserPickerDevice = CastDevice(
  id: browserPickerDeviceId,
  name: '',
);

/// [CastBackend] for the web version on top of [BrowserCastBridge] (Default
/// Media Receiver). Discovery is up to the browser; [startSession] opens its
/// picker.
class BrowserCastBackend implements CastBackend {
  BrowserCastBackend(this._bridge) {
    _bridge.onChange(_update);
    _snapshot();
  }

  final BrowserCastBridge _bridge;
  final StreamController<List<CastDevice>> _devices =
      StreamController<List<CastDevice>>.broadcast();
  final StreamController<CastLinkState> _links =
      StreamController<CastLinkState>.broadcast();

  List<CastDevice> _list = const <CastDevice>[];
  CastLinkState _link = CastLinkState.none;
  bool _closed = false;

  void _snapshot() {
    final state = _bridge.castState;
    _list = switch (state) {
      'NOT_CONNECTED' ||
      'CONNECTING' ||
      'CONNECTED' => const <CastDevice>[browserPickerDevice],
      _ => const <CastDevice>[],
    };
    _link = switch (state) {
      'CONNECTED' => CastLinkState(CastLink.connected, _device()),
      'CONNECTING' => const CastLinkState(
        CastLink.connecting,
        browserPickerDevice,
      ),
      _ => CastLinkState.none,
    };
  }

  CastDevice _device() {
    final id = _bridge.deviceId;
    final name = _bridge.deviceName;
    return CastDevice(
      id: id.isEmpty ? browserPickerDeviceId : id,
      name: name.isEmpty ? 'Chromecast' : name,
    );
  }

  void _update() {
    if (_closed) return;
    final devices = _list;
    final link = _link;
    _snapshot();
    if (!_sameIds(devices, _list)) _devices.add(_list);
    if (link != _link || link.device?.name != _link.device?.name) {
      _links.add(_link);
    }
  }

  static bool _sameIds(List<CastDevice> a, List<CastDevice> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  @override
  List<CastDevice> get devices => _list;

  @override
  Stream<List<CastDevice>> get devicesStream => _devices.stream;

  @override
  CastLinkState get link => _link;

  @override
  Stream<CastLinkState> get linkStream => _links.stream;

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<bool> startSession(CastDevice device) async {
    final ok = await _bridge.requestSession();
    _update();
    return ok;
  }

  @override
  Future<void> endSession() async {
    _bridge.endSession();
    _update();
  }

  @override
  Future<void> load(CastMedia media) async {
    final ok = await _bridge.loadMedia(
      url: media.streamUrl.toString(),
      contentType: 'audio/mpeg',
      title: media.title,
      artist: media.artist,
      album: media.stationName,
      imageUrl: media.imageUrl?.toString(),
    );
    if (!ok) throw StateError('Cast load failed: $media');
  }

  @override
  Future<void> stopMedia() => _bridge.stopMedia();

  @override
  void setVolume(double volume) => _bridge.setVolume(volume);

  @override
  Future<void> dispose() async {
    _closed = true;
    await _devices.close();
    await _links.close();
  }
}

/// Starts the web backend: only with consent, a supporting browser and a
/// loaded SDK; otherwise `null` (cast button stays inactive).
Future<CastBackend?> createBrowserCastBackend(BrowserCastBridge bridge) async {
  if (!bridge.supported || bridge.decision != true) return null;
  if (!await bridge.loadSdk()) return null;
  return BrowserCastBackend(bridge);
}
