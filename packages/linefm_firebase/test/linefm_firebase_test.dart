import 'package:firebase_analytics_platform_interface/firebase_analytics_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_crashlytics_platform_interface/firebase_crashlytics_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_firebase/linefm_firebase.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

const _crashlyticsChannel = 'plugins.flutter.io/firebase_crashlytics';

final _options = CoreFirebaseOptions(
  apiKey: 'key',
  projectId: 'project',
  appId: 'app',
  messagingSenderId: 'sender',
);

class _CoreHost implements TestFirebaseCoreHostApi {
  int initializeAppCalls = 0;

  CoreInitializeResponse _response(String name) => CoreInitializeResponse(
    name: name,
    options: _options,
    pluginConstants: {
      _crashlyticsChannel: <String, Object?>{
        'isCrashlyticsCollectionEnabled': true,
      },
    },
  );

  @override
  Future<CoreInitializeResponse> initializeApp(
    String appName,
    CoreFirebaseOptions initializeAppRequest,
  ) async {
    initializeAppCalls++;
    return _response(appName);
  }

  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [];

  @override
  Future<CoreFirebaseOptions> optionsFromResource() async => _options;
}

class _FakeAnalytics extends FirebaseAnalyticsPlatform
    with MockPlatformInterfaceMixin {
  final enabled = <bool>[];
  final events = <({String name, Map<String, Object?>? parameters})>[];

  @override
  FirebaseAnalyticsPlatform delegateFor({
    required FirebaseApp app,
    Map<String, dynamic>? webOptions,
  }) => this;

  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) async {
    this.enabled.add(enabled);
  }

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object?>? parameters,
    AnalyticsCallOptions? callOptions,
  }) async {
    events.add((name: name, parameters: parameters));
  }
}

class _FakeCrashlytics extends FirebaseCrashlyticsPlatform
    with MockPlatformInterfaceMixin {
  _FakeCrashlytics() : super(appInstance: Firebase.app());

  final enabled = <bool>[];
  final errors = <({String exception, bool fatal})>[];

  @override
  FirebaseCrashlyticsPlatform setInitialValues({
    required bool isCrashlyticsCollectionEnabled,
  }) => this;

  @override
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async {
    this.enabled.add(enabled);
  }

  @override
  Future<void> recordError({
    required String exception,
    required String information,
    required String? reason,
    bool fatal = false,
    String? buildId,
    List<String> loadingUnits = const [],
    List<Map<String, String>>? stackTraceElements,
  }) async {
    errors.add((exception: exception, fatal: fatal));
  }
}

FirebaseEnvironment _env({
  bool isWeb = false,
  TargetPlatform platform = TargetPlatform.android,
  String apiKey = 'key',
  String projectId = 'project',
  String senderId = 'sender',
  String appId = 'app',
}) => FirebaseEnvironment(
  isWeb: isWeb,
  platform: platform,
  apiKey: apiKey,
  projectId: projectId,
  senderId: senderId,
  appIdAndroid: appId,
  appIdIos: appId,
  appIdMacos: appId,
  appIdWeb: appId,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final core = _CoreHost();
  late _FakeAnalytics analytics;
  late _FakeCrashlytics crashlytics;

  setUpAll(() async {
    TestFirebaseCoreHostApi.setUp(core);
    // The wrappers cache their singletons, so the app has to exist before the
    // Crashlytics fake is built and before the first `.instance` access.
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'key',
        appId: 'app',
        messagingSenderId: 'sender',
        projectId: 'project',
      ),
    );
    analytics = _FakeAnalytics();
    crashlytics = _FakeCrashlytics();
    FirebaseAnalyticsPlatform.instance = analytics;
    FirebaseCrashlyticsPlatform.instance = crashlytics;
    core.initializeAppCalls = 0;
  });

  setUp(() {
    analytics.enabled.clear();
    analytics.events.clear();
    crashlytics.enabled.clear();
    crashlytics.errors.clear();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('FirebaseEnvironment.supported', () {
    test('is true on web regardless of the platform', () {
      expect(
        _env(isWeb: true, platform: TargetPlatform.windows).supported,
        isTrue,
      );
    });

    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ]) {
      test('is true on $platform', () {
        expect(_env(platform: platform).supported, isTrue);
      });
    }

    for (final platform in [
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      test('is false on $platform', () {
        expect(_env(platform: platform).supported, isFalse);
      });
    }
  });

  group('FirebaseEnvironment.appId', () {
    test('picks the id of the current platform', () {
      const ids = (android: 'a', ios: 'i', macos: 'm');
      FirebaseEnvironment on(TargetPlatform platform) => FirebaseEnvironment(
        isWeb: false,
        platform: platform,
        appIdAndroid: ids.android,
        appIdIos: ids.ios,
        appIdMacos: ids.macos,
        appIdWeb: 'w',
      );
      expect(on(TargetPlatform.android).appId, 'a');
      expect(on(TargetPlatform.iOS).appId, 'i');
      expect(on(TargetPlatform.macOS).appId, 'm');
    });

    test('prefers the web id on web', () {
      const env = FirebaseEnvironment(
        isWeb: true,
        platform: TargetPlatform.android,
        appIdAndroid: 'a',
        appIdWeb: 'w',
      );
      expect(env.appId, 'w');
    });

    test('is empty on unsupported platforms', () {
      const env = FirebaseEnvironment(
        isWeb: false,
        platform: TargetPlatform.windows,
        appIdAndroid: 'a',
      );
      expect(env.appId, isEmpty);
    });
  });

  group('FirebaseEnvironment.configured', () {
    test('is true when every value is present', () {
      expect(_env().configured, isTrue);
    });

    test('is false when the api key is missing', () {
      expect(_env(apiKey: '').configured, isFalse);
    });

    test('is false when the project id is missing', () {
      expect(_env(projectId: '').configured, isFalse);
    });

    test('is false when the sender id is missing', () {
      expect(_env(senderId: '').configured, isFalse);
    });

    test('is false when the app id of the platform is missing', () {
      expect(_env(appId: '').configured, isFalse);
    });
  });

  group('FirebaseEnvironment.build', () {
    test('reads the platform and has no dart-define values in tests', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final env = FirebaseEnvironment.build();
      expect(env.platform, TargetPlatform.iOS);
      expect(env.isWeb, kIsWeb);
      expect(env.apiKey, isEmpty);
      expect(env.projectId, isEmpty);
      expect(env.senderId, isEmpty);
      expect(env.appIdAndroid, isEmpty);
      expect(env.appIdIos, isEmpty);
      expect(env.appIdMacos, isEmpty);
      expect(env.appIdWeb, isEmpty);
    });
  });

  group('LinefmFirebase static getters', () {
    test('supported follows the current platform', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(LinefmFirebase.supported, isTrue);
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(LinefmFirebase.supported, isFalse);
    });

    test('configured is false without dart-define values', () {
      expect(LinefmFirebase.configured, isFalse);
    });
  });

  group('LinefmFirebase before init', () {
    test('default constructor reads the build environment', () async {
      final firebase = LinefmFirebase();
      await firebase.init();
      expect(core.initializeAppCalls, 0);
    });

    test('init does nothing on an unsupported platform', () async {
      final firebase = LinefmFirebase(
        environment: _env(platform: TargetPlatform.windows),
      );
      await firebase.init();
      expect(core.initializeAppCalls, 0);
    });

    test('init does nothing without configuration', () async {
      final firebase = LinefmFirebase(environment: _env(apiKey: ''));
      await firebase.init();
      expect(core.initializeAppCalls, 0);
    });

    test('every call is a no-op while not initialised', () async {
      final firebase = LinefmFirebase(environment: _env());
      await firebase.setEnabled(enabled: true);
      await firebase.logScreen('home');
      await firebase.logEvent('play', {'station': 'main'});
      await firebase.recordError(StateError('x'), StackTrace.current);
      expect(analytics.enabled, isEmpty);
      expect(analytics.events, isEmpty);
      expect(crashlytics.enabled, isEmpty);
      expect(crashlytics.errors, isEmpty);
    });
  });

  group('LinefmFirebase after init', () {
    late LinefmFirebase firebase;

    setUp(() async {
      firebase = LinefmFirebase(environment: _env());
      await firebase.init();
    });

    test('init is idempotent', () async {
      await firebase.init();
      await firebase.init();
      await firebase.logScreen('still-works');
      expect(analytics.events, hasLength(1));
    });

    test('setEnabled switches analytics and crashlytics', () async {
      await firebase.setEnabled(enabled: true);
      await firebase.setEnabled(enabled: false);
      expect(analytics.enabled, [true, false]);
      expect(crashlytics.enabled, [true, false]);
    });

    test('setEnabled leaves crashlytics alone on web', () async {
      final web = LinefmFirebase(environment: _env(isWeb: true));
      await web.init();
      await web.setEnabled(enabled: true);
      expect(analytics.enabled, [true]);
      expect(crashlytics.enabled, isEmpty);
    });

    test('logScreen sends a screen_view event', () async {
      await firebase.logScreen('home');
      expect(analytics.events, hasLength(1));
      expect(analytics.events.single.name, 'screen_view');
      expect(analytics.events.single.parameters, {'screen_name': 'home'});
    });

    test('logEvent forwards the parameters', () async {
      await firebase.logEvent('play', {'station': 'main', 'count': 2});
      expect(analytics.events.single.name, 'play');
      expect(analytics.events.single.parameters, {
        'station': 'main',
        'count': 2,
      });
    });

    test('logEvent sends null parameters for an empty map', () async {
      await firebase.logEvent('stop', {});
      expect(analytics.events.single.name, 'stop');
      expect(analytics.events.single.parameters, isNull);
    });

    test('recordError reports non-fatal errors by default', () async {
      await firebase.recordError(StateError('boom'), StackTrace.current);
      expect(crashlytics.errors, hasLength(1));
      expect(crashlytics.errors.single.exception, contains('boom'));
      expect(crashlytics.errors.single.fatal, isFalse);
    });

    test('recordError can report fatal errors', () async {
      await firebase.recordError(
        StateError('fatal'),
        StackTrace.current,
        fatal: true,
      );
      expect(crashlytics.errors.single.fatal, isTrue);
    });

    test('recordError is skipped on web', () async {
      final web = LinefmFirebase(environment: _env(isWeb: true));
      await web.init();
      await web.recordError(StateError('web'), StackTrace.current);
      expect(crashlytics.errors, isEmpty);
    });
  });
}
