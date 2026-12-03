// Host tests for the flutter_chrome_cast adapter: events coming from the
// native side and the Android variants. The native side is simulated with
// mock channel handlers and platform messages.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_chrome_cast/flutter_chrome_cast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_backend_plugin.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';

const _context = MethodChannel('google_cast.context');
const _discovery = MethodChannel('google_cast.discovery_manager');
const _session = MethodChannel('google_cast.session_manager');
const _media = MethodChannel('google_cast.remote_media_client');

class _Session extends GoogleCastSession {
  _Session(GoogleCastConnectState state, {super.device})
    : super(
        sessionID: 's',
        connectionState: state,
        currentDeviceMuted: false,
        currentDeviceVolume: 1,
        deviceStatusText: '',
      );
}

Map<String, Object?> _deviceMap(String id, String name, int index) =>
    <String, Object?>{
      'deviceID': id,
      'friendlyName': name,
      'modelName': 'Chromecast',
      'statusText': '',
      'deviceVersion': '1',
      'isOnLocalNetwork': true,
      'category': 'cast',
      'uniqueID': 'u-$id',
      'index': index,
    };

Map<String, Object?> _sessionMap(GoogleCastConnectState state) =>
    <String, Object?>{
      'device': _deviceMap('tv', 'Wohnzimmer', 0),
      'sessionID': 's',
      'connectionState': state.index,
      'currentDeviceMuted': false,
      'currentDeviceVolume': 1.0,
    };

/// Native to Dart call, as the host side of the plugin would send it.
Future<void> _fromNative(String channel, String method, Object? args) {
  const codec = StandardMethodCodec();
  return TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel,
        codec.encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String, List<MethodCall>>{};

  void record(MethodChannel channel, Object? result) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.putIfAbsent(channel.name, () => <MethodCall>[]).add(call);
      return result;
    });
  }

  setUp(() {
    calls.clear();
    record(_context, true);
    record(_discovery, null);
    record(_session, true);
    record(_media, null);
  });

  tearDown(() {
    for (final c in [_context, _discovery, _session, _media]) {
      messenger.setMockMethodCallHandler(c, null);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  test('android uses the Android options and media information', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final backend = (await createPluginBackend())!;
    expect(
      calls['google_cast.context']!.single.arguments,
      isA<Map<Object?, Object?>>(),
    );
    await backend.load(
      CastMedia(
        streamUrl: Uri.parse('https://stream.example/main'),
        title: 'Song',
        artist: 'Artist',
        stationName: 'LineFM +MAIN',
      ),
    );
    final load = calls['google_cast.remote_media_client']!.singleWhere(
      (c) => c.method == 'loadMedia',
    );
    expect(load.arguments, isA<Map<Object?, Object?>>());
    await backend.dispose();
  });

  test('iOS uses the iOS media information', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final backend = (await createPluginBackend())!;
    await backend.load(
      CastMedia(
        streamUrl: Uri.parse('https://stream.example/main'),
        title: 'Song',
        artist: 'Artist',
        stationName: 'LineFM +MAIN',
      ),
    );
    final load = calls['google_cast.remote_media_client']!.singleWhere(
      (c) => c.method == 'loadMedia',
    );
    expect(load.arguments, isA<Map<Object?, Object?>>());
    await backend.dispose();
  });

  test('castLinkOf maps every connection state and a missing device', () {
    expect(castLinkOf(null), CastLinkState.none);
    const states = <GoogleCastConnectState, CastLink>{
      GoogleCastConnectState.disconnected: CastLink.disconnected,
      GoogleCastConnectState.connecting: CastLink.connecting,
      GoogleCastConnectState.connected: CastLink.connected,
      GoogleCastConnectState.disconnecting: CastLink.disconnecting,
    };
    for (final entry in states.entries) {
      final link = castLinkOf(_Session(entry.key));
      expect(link.link, entry.value);
      expect(link.device, isNull);
    }
    final device = GoogleCastIosDevice.fromMap(
      _deviceMap('tv', 'Wohnzimmer', 0),
    );
    final withDevice = castLinkOf(
      _Session(GoogleCastConnectState.connected, device: device),
    );
    expect(withDevice.device, const CastDevice(id: 'tv', name: 'Wohnzimmer'));
  });

  test('device and session events of the plugin reach the backend', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _fromNative('google_cast.discovery_manager', 'onDevicesChanged', [
      _deviceMap('tv', 'Wohnzimmer', 0),
    ]);
    await _fromNative(
      'google_cast.session_manager',
      'onCurrentSessionChanged',
      _sessionMap(GoogleCastConnectState.connecting),
    );
    final backend = (await createPluginBackend())!;
    // The plugin replays its current value to new listeners; let that pass.
    await pumpEventQueue();
    const tv = CastDevice(id: 'tv', name: 'Wohnzimmer');
    expect(backend.devices, const <CastDevice>[tv]);
    expect(backend.link, const CastLinkState(CastLink.connecting, tv));

    final devices = <List<CastDevice>>[];
    final links = <CastLinkState>[];
    backend.devicesStream.listen(devices.add);
    backend.linkStream.listen(links.add);

    await _fromNative('google_cast.discovery_manager', 'onDevicesChanged', [
      _deviceMap('tv', 'Wohnzimmer', 0),
      _deviceMap('sp', 'Küche', 1),
    ]);
    // Unchanged session: dropped. Connected session: passes.
    await _fromNative(
      'google_cast.session_manager',
      'onCurrentSessionChanged',
      _sessionMap(GoogleCastConnectState.connecting),
    );
    await _fromNative(
      'google_cast.session_manager',
      'onCurrentSessionChanged',
      _sessionMap(GoogleCastConnectState.connected),
    );
    await pumpEventQueue();
    expect(devices.single.map((d) => d.id), <String>['tv', 'sp']);
    expect(links.single, const CastLinkState(CastLink.connected, tv));

    // A known device starts the session through its index in the list.
    expect(await backend.startSession(tv), isTrue);
    final start = calls['google_cast.session_manager']!.singleWhere(
      (c) => c.method == 'startSessionWithDevice',
    );
    expect(start.arguments, 0);
    await backend.dispose();
  });
}
