import Flutter
import UIKit
import UserNotifications

/// Native side of the channel `de.linefm.app/alarm_ios` (radio alarm iOS,
/// spec 2.2). Contract: doc comment of `IosAlarmPlatform` in
/// `lib/services/alarm/alarm_ios.dart`.
///
/// * `requestPermission` -> Bool (notifications with sound).
/// * `schedule` `{id, hour, minute, weekdays: [ISO 1 = Mon ... 7 = Sun],
///   title, body, url}`: replaces all notifications of this `id`. One
///   repeating `UNCalendarNotificationTrigger` per weekday with identifier
///   `id#<ISO weekday>`; empty weekdays = one-off (`id#once`).
///   Sound: system sound (`UNNotificationSound.default`, decision 40).
/// * `cancel` `{id}`: removes scheduled and delivered notifications.
/// * `retain` `{ids}`: removes all alarm notifications whose `id` is not in
///   the list (orphaned rules).
///
/// Tapping the notification opens `url` (`linefm://play?station=slug`).
/// The link goes through the URL scheme into the scene and from there through
/// Flutter's deep linking to the `DeepLinkObserver`, which starts the station.
final class AlarmNotifications: NSObject, UNUserNotificationCenterDelegate {
  static let shared = AlarmNotifications()
  static let channelName = "de.linefm.app/alarm_ios"
  static let categoryIdentifier = "de.linefm.app.alarm"
  static let urlKey = "linefm_url"

  /// Receives all notifications that do not come from the alarm (plugins via
  /// FlutterAppDelegate).
  weak var fallbackDelegate: UNUserNotificationCenterDelegate?

  private var channel: FlutterMethodChannel?
  private let center = UNUserNotificationCenter.current()

  private override init() {
    super.init()
  }

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    self.channel = channel
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestPermission":
      center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
        DispatchQueue.main.async { result(granted) }
      }
    case "schedule":
      schedule(call.arguments as? [String: Any] ?? [:], result: result)
    case "cancel":
      guard let id = (call.arguments as? [String: Any])?["id"] as? String else {
        result(FlutterError(code: "bad_args", message: "id fehlt", details: nil))
        return
      }
      cancel(id: id)
      result(nil)
    case "retain":
      let ids = (call.arguments as? [String: Any])?["ids"] as? [String] ?? []
      retain(ids: Set(ids), result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Planen

  /// All identifiers that can belong to an alarm ID.
  static func identifiers(for id: String) -> [String] {
    ["\(id)#once"] + (1...7).map { "\(id)#\($0)" }
  }

  /// ISO-Wochentag (1 = Montag ... 7 = Sonntag) -> Calendar-Wochentag
  /// (1 = Sonntag ... 7 = Samstag).
  static func calendarWeekday(iso: Int) -> Int {
    iso % 7 + 1
  }

  private func schedule(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let id = args["id"] as? String,
      let hour = args["hour"] as? Int,
      let minute = args["minute"] as? Int,
      (0...23).contains(hour), (0...59).contains(minute)
    else {
      result(FlutterError(code: "bad_args", message: "id/hour/minute fehlen", details: nil))
      return
    }
    let weekdays = (args["weekdays"] as? [Int] ?? []).filter { (1...7).contains($0) }
    let content = UNMutableNotificationContent()
    content.title = args["title"] as? String ?? "LINEFM Radio"
    content.body = args["body"] as? String ?? ""
    content.sound = .default
    content.categoryIdentifier = Self.categoryIdentifier
    if let url = args["url"] as? String {
      content.userInfo = [Self.urlKey: url]
    }

    var requests: [UNNotificationRequest] = []
    if weekdays.isEmpty {
      var date = DateComponents()
      date.hour = hour
      date.minute = minute
      let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: false)
      requests.append(
        UNNotificationRequest(identifier: "\(id)#once", content: content, trigger: trigger))
    } else {
      for iso in Set(weekdays).sorted() {
        var date = DateComponents()
        date.weekday = Self.calendarWeekday(iso: iso)
        date.hour = hour
        date.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
        requests.append(
          UNNotificationRequest(identifier: "\(id)#\(iso)", content: content, trigger: trigger))
      }
    }

    cancel(id: id)
    let group = DispatchGroup()
    let errors = ErrorBox()
    for request in requests {
      group.enter()
      center.add(request) { error in
        if let error { errors.record(error) }
        group.leave()
      }
    }
    group.notify(queue: .main) {
      if let firstError = errors.first {
        result(
          FlutterError(
            code: "schedule_failed", message: firstError.localizedDescription, details: nil))
      } else {
        result(nil)
      }
    }
  }

  private func cancel(id: String) {
    let ids = Self.identifiers(for: id)
    center.removePendingNotificationRequests(withIdentifiers: ids)
    center.removeDeliveredNotifications(withIdentifiers: ids)
  }

  /// Alarm ID from an identifier `id#once` or `id#<ISO>`.
  static func alarmId(fromIdentifier identifier: String) -> String {
    guard let hash = identifier.lastIndex(of: "#") else { return identifier }
    return String(identifier[..<hash])
  }

  /// Removes all alarm notifications whose rule no longer exists.
  private func retain(ids: Set<String>, result: @escaping FlutterResult) {
    let category = Self.categoryIdentifier
    center.getPendingNotificationRequests { [center] requests in
      let orphans = requests
        .filter { $0.content.categoryIdentifier == category }
        .map(\.identifier)
        .filter { !ids.contains(Self.alarmId(fromIdentifier: $0)) }
      center.removePendingNotificationRequests(withIdentifiers: orphans)
      center.getDeliveredNotifications { delivered in
        let stale = delivered
          .map(\.request)
          .filter { $0.content.categoryIdentifier == category }
          .map(\.identifier)
          .filter { !ids.contains(Self.alarmId(fromIdentifier: $0)) }
        center.removeDeliveredNotifications(withIdentifiers: stale)
        DispatchQueue.main.async { result(nil) }
      }
    }
  }

  // MARK: - UNUserNotificationCenterDelegate

  private func isAlarm(_ notification: UNNotification) -> Bool {
    notification.request.content.categoryIdentifier == Self.categoryIdentifier
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard isAlarm(notification) else {
      if let fallback = fallbackDelegate,
        fallback.responds(
          to: #selector(
            UNUserNotificationCenterDelegate.userNotificationCenter(_:willPresent:withCompletionHandler:)
          ))
      {
        fallback.userNotificationCenter?(
          center, willPresent: notification, withCompletionHandler: completionHandler)
      } else {
        completionHandler([])
      }
      return
    }
    // Show the alarm with sound even when the app is open.
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let notification = response.notification
    guard isAlarm(notification) else {
      if let fallback = fallbackDelegate,
        fallback.responds(
          to: #selector(
            UNUserNotificationCenterDelegate.userNotificationCenter(_:didReceive:withCompletionHandler:)
          ))
      {
        fallback.userNotificationCenter?(
          center, didReceive: response, withCompletionHandler: completionHandler)
      } else {
        completionHandler()
      }
      return
    }
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
      let raw = notification.request.content.userInfo[Self.urlKey] as? String,
      let url = URL(string: raw), url.scheme == "linefm"
    {
      // Own URL scheme: arrives in Flutter through scene(_:openURLContexts:) or,
      // on a cold start, through the connection options.
      DispatchQueue.main.async {
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
      }
    }
    completionHandler()
  }
}

/// Collects the first error of parallel `add` callbacks (thread-safe).
private final class ErrorBox: @unchecked Sendable {
  private let lock = NSLock()
  private var stored: Error?

  func record(_ error: Error) {
    lock.lock()
    if stored == nil { stored = error }
    lock.unlock()
  }

  var first: Error? {
    lock.lock()
    defer { lock.unlock() }
    return stored
  }
}
