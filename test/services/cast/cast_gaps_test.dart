import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';

import 'cast_helpers.dart';

void main() {
  final station = stationsCatalog.first;

  group('value types', () {
    test('CastDevice compares by id', () {
      const a = CastDevice(id: 'x', name: 'A');
      const b = CastDevice(id: 'x', name: 'B');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const CastDevice(id: 'y', name: 'A')));
    });

    test('CastState compares all parts and hashes consistently', () {
      const one = CastState(
        available: true,
        devices: <CastDevice>[tv],
        connectedDevice: tv,
      );
      const same = CastState(
        available: true,
        devices: <CastDevice>[tv],
        connectedDevice: tv,
      );
      expect(one, same);
      expect(one.hashCode, same.hashCode);
      expect(one.isPlayingMedia, isFalse);
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[tv, speaker],
            connectedDevice: tv,
          ),
        ),
      );
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[speaker],
            connectedDevice: tv,
          ),
        ),
      );
      expect(
        one,
        isNot(
          const CastState(
            available: true,
            devices: <CastDevice>[CastDevice(id: 'tv', name: 'Anders')],
            connectedDevice: tv,
          ),
        ),
      );
      expect(one, isNot(const CastState()));
    });

    test('CastLinkState and CastMedia compare and hash by value', () {
      const link = CastLinkState(CastLink.connected, tv);
      expect(link, const CastLinkState(CastLink.connected, tv));
      expect(
        link.hashCode,
        const CastLinkState(CastLink.connected, tv).hashCode,
      );
      expect(link, isNot(const CastLinkState(CastLink.connecting, tv)));

      final media = CastMedia(
        streamUrl: Uri.parse('https://s/x'),
        title: 'T',
        artist: 'A',
        stationName: 'S',
      );
      final copy = CastMedia(
        streamUrl: Uri.parse('https://s/x'),
        title: 'T',
        artist: 'A',
        stationName: 'S',
      );
      expect(media, copy);
      expect(media.hashCode, copy.hashCode);
      expect(media.toString(), 'CastMedia(A - T @ S)');
    });
  });

  group('NoopCastService', () {
    test('answers without effect', () async {
      const service = NoopCastService();
      expect(service.state, const CastState());
      expect(await service.states.first, const CastState());
      await service.startDiscovery();
      await service.stopDiscovery();
      await service.connect(tv);
      await service.disconnect();
      await service.cast(station, null);
      await service.updateTrack(station, null);
      await service.stopMedia();
      await service.setVolume(0.5);
      await service.dispose();
    });
  });
}
