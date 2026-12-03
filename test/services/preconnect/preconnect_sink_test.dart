import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect_dom.dart';

void main() {
  test('outside the browser the sink is a silent no-op', () {
    final sink = createPreconnectSink();
    expect(() => sink.preconnect(lautStreamOrigins), returnsNormally);
    expect(() => sink.remove(lautStreamOrigins), returnsNormally);
  });

  test('the default provider yields that no-op sink', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sink = container.read(preconnectSinkProvider);
    expect(sink.runtimeType.toString(), '_NoopSink');
  });
}
