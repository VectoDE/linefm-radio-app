import Flutter
import UIKit
import UserNotifications

/// Entry point of the iOS app.
///
/// The FlutterEngine is created and started once here. The phone scene
/// (SceneDelegate) and the CarPlay scene (CarPlaySceneDelegate) share this
/// engine. This way Dart also runs when the app is only started through
/// CarPlay and the phone is locked (spec 2.2 CarPlay).
@main
@objc class AppDelegate: FlutterAppDelegate {
  /// Shared engine for all scenes.
  lazy var flutterEngine: FlutterEngine = FlutterEngine(
    name: "linefm",
    project: nil,
    allowHeadlessExecution: true
  )

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()
    GeneratedPluginRegistrant.register(with: flutterEngine)
    registerNativeChannels(engine: flutterEngine)

    // Alarm notifications: tapping starts the station, show them in the
    // foreground anyway. Everything else goes to FlutterAppDelegate (plugins).
    let center = UNUserNotificationCenter.current()
    AlarmNotifications.shared.fallbackDelegate = self
    center.delegate = AlarmNotifications.shared

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Own channels of the app (not through plugins): CarPlay, alarm, AirPlay.
  private func registerNativeChannels(engine: FlutterEngine) {
    let messenger = engine.binaryMessenger
    CarPlayChannel.shared.attach(messenger: messenger)
    AlarmNotifications.shared.attach(messenger: messenger)

    if let registrar = engine.registrar(forPlugin: "LinefmAirPlayRoutePicker") {
      AirPlayRoutePicker.register(with: registrar)
    }
  }
  // Scenes: roles (phone, CarPlay) are in the scene manifest of
  // Info.plist; UIKit picks the configuration itself.
}
