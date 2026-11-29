import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect.dart';

class _RecordingSink implements PreconnectSink {
  final calls = <List<String>>[];

  @override
  void preconnect(List<String> origins) => calls.add(origins);
}

class _Consent extends StorageConsentNotifier {
  _Consent(this.initial);

  final bool initial;

  @override
  bool build() => initial;

  @override
  Future<void> set({required bool value}) async => state = value;
}

ProviderContainer _container(_RecordingSink sink, {required bool consent}) {
  final c = ProviderContainer(
    overrides: [
      preconnectSinkProvider.overrideWithValue(sink),
      storageConsentProvider.overrideWith(() => _Consent(consent)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('no connection to laut.fm without confirmation', () {
    final sink = _RecordingSink();
    _container(sink, consent: false).read(streamPreconnectProvider);
    expect(sink.calls, isEmpty);
  });

  test('preconnects once after the confirmation', () async {
    final sink = _RecordingSink();
    final c = _container(sink, consent: false)..read(streamPreconnectProvider);
    await c.read(storageConsentProvider.notifier).set(value: true);
    await c.read(storageConsentProvider.notifier).set(value: false);
    await c.read(storageConsentProvider.notifier).set(value: true);
    expect(sink.calls, <List<String>>[lautStreamOrigins]);
  });

  test('a stored confirmation preconnects at start', () {
    final sink = _RecordingSink();
    _container(sink, consent: true).read(streamPreconnectProvider);
    expect(sink.calls, <List<String>>[lautStreamOrigins]);
    expect(lautStreamOrigins, everyElement(startsWith('https://')));
  });
}
