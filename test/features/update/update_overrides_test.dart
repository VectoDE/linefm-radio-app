import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/update/update_controller.dart';

class _TrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw StateError('no request expected');

  @override
  void close() => closed = true;
}

void main() {
  test('flag off: main() adds nothing, no client is created', () {
    var created = 0;
    final overrides = updaterOverrides(
      const AppConfig(),
      clientFactory: () {
        created++;
        return _TrackingClient();
      },
    );
    expect(overrides, isEmpty);
    expect(created, 0);
    final c = ProviderContainer(overrides: overrides);
    addTearDown(c.dispose);
    expect(c.read(updateServiceProvider), isNull);
    expect(c.read(updateControllerProvider).phase, UpdatePhase.inactive);
  });

  test('flag on: the real service is wired and its client closed again', () {
    final client = _TrackingClient();
    var created = 0;
    final c = ProviderContainer(
      overrides: updaterOverrides(
        const AppConfig(updaterEnabled: true),
        clientFactory: () {
          created++;
          return client;
        },
      ),
    );
    expect(created, 0, reason: 'created lazily, with the first use');
    expect(c.read(updateServiceProvider), isNotNull);
    expect(created, 1);
    expect(client.closed, isFalse);
    c.dispose();
    expect(client.closed, isTrue);
  });
}
