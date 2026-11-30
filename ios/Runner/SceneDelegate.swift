import Flutter
import UIKit

/// Phone scene. Shows the shared FlutterEngine from the AppDelegate
/// (instead of an engine of its own from the storyboard), so that CarPlay and
/// the phone use the same Dart instance.
///
/// The base class passes scene events on to the plugins and delivers links
/// (`linefm://play?station=...`, later universal links) as route information
/// through Flutter's deep linking. There the `DeepLinkObserver`
/// (lib/platform/deep_links.dart) picks them up. So that Flutter already knows
/// the engine when connecting (cold-start link), the window is created before
/// calling `super`.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let windowScene = scene as? UIWindowScene,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate
    {
      let engine = appDelegate.flutterEngine
      let controller: FlutterViewController
      if let existing = engine.viewController {
        controller = existing
      } else {
        controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
      }
      let window = UIWindow(windowScene: windowScene)
      window.rootViewController = controller
      self.window = window
      window.makeKeyAndVisible()
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    super.sceneDidDisconnect(scene)
    // Keep the engine running (playback, CarPlay); only give up the view,
    // so that a new phone scene can show it again.
    if let controller = window?.rootViewController as? FlutterViewController,
      let appDelegate = UIApplication.shared.delegate as? AppDelegate,
      appDelegate.flutterEngine.viewController === controller
    {
      appDelegate.flutterEngine.viewController = nil
    }
    window = nil
  }
}
