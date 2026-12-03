import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/platform/television.dart';

void main() {
  tearDown(() => PlatformInfo.televisionDetected = false);

  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/television');

  void answer(Object? Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => handler(call));
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  test('asks the host on Android and stores the answer', () async {
    answer((call) => call.method == 'isTelevision');
    expect(await detectTelevision(channel: channel, android: true), isTrue);
    expect(PlatformInfo.current().isTelevision, isTrue);
  });

  test('does not ask outside Android', () async {
    answer((call) => throw StateError('must not be called'));
    expect(await detectTelevision(channel: channel, android: false), isFalse);
    expect(PlatformInfo.current().isTelevision, isFalse);
  });

  test('a failing host counts as no television', () async {
    answer((call) => throw PlatformException(code: 'x'));
    expect(await detectTelevision(channel: channel, android: true), isFalse);
  });

  test('without a parameter the running platform decides', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(await detectTelevision(channel: channel), isFalse);
    expect(PlatformInfo.televisionDetected, isFalse);
  });
}
