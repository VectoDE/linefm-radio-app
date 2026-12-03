import CryptoKit
import Foundation
import UIKit

#if canImport(AlarmKit)
  import AlarmKit
  import AppIntents
  import SwiftUI

  /// Radio alarm through AlarmKit (iOS 26.1 and later). The system rings the
  /// alarm like the Clock app, also in silent mode and Focus, and shows two
  /// buttons: stop, and "Radio", which opens the app and starts the station
  /// through the deep link `linefm://play?station=slug`.
  ///
  /// One AlarmKit alarm per rule. AlarmKit identifies alarms by UUID, so the
  /// rule id is mapped to a stable UUID (``uuid(for:)``); every AlarmKit
  /// alarm of this app belongs to a rule, which lets ``retain(ids:)`` remove
  /// orphans without a stored mapping.
  ///
  /// Signatures checked against the AlarmKit reference on 2026-12-02
  /// (https://developer.apple.com/documentation/alarmkit):
  /// * `AlarmPresentation.Alert(title:secondaryButton:secondaryButtonBehavior:)`
  ///   is iOS 26.1+; the 26.0 initializer with `stopButton` is deprecated,
  ///   hence the 26.1 floor (26.0 devices use the notification fallback).
  /// * `AlarmManager.AlarmConfiguration.alarm(schedule:attributes:stopIntent:
  ///   secondaryIntent:sound:)`, `Alarm.Schedule.Relative(time:repeats:)` with
  ///   `.never` / `.weekly([Locale.Weekday])`, `AlarmManager.schedule(id:
  ///   configuration:) async throws -> Alarm`, `cancel(id:) throws`,
  ///   `alarms { get throws }`, `requestAuthorization() async throws`.
  /// * `AppIntent.supportedModes` (iOS 26.0) replaces `openAppWhenRun`,
  ///   deprecated in iOS 26.0.
  @available(iOS 26.1, *)
  enum AlarmKitScheduler {
    struct Metadata: AlarmMetadata {}

    static var manager: AlarmManager { AlarmManager.shared }

    /// True unless the user declined AlarmKit; then the notification path runs.
    static var usable: Bool { manager.authorizationState != .denied }

    static var authorized: Bool { manager.authorizationState == .authorized }

    static func requestAuthorization() async -> Bool {
      switch manager.authorizationState {
      case .authorized: return true
      case .denied: return false
      default: break
      }
      return (try? await manager.requestAuthorization()) == .authorized
    }

    /// Stable UUID for a rule id (first 16 bytes of SHA-256, RFC 4122 v5 bits).
    static func uuid(for id: String) -> UUID {
      var bytes = Array(SHA256.hash(data: Data(id.utf8)).prefix(16))
      bytes[6] = (bytes[6] & 0x0F) | 0x50
      bytes[8] = (bytes[8] & 0x3F) | 0x80
      return UUID(
        uuid: (
          bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
          bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    /// ISO weekday (1 = Monday ... 7 = Sunday) -> Locale.Weekday.
    static func weekday(iso: Int) -> Locale.Weekday? {
      switch iso {
      case 1: return .monday
      case 2: return .tuesday
      case 3: return .wednesday
      case 4: return .thursday
      case 5: return .friday
      case 6: return .saturday
      case 7: return .sunday
      default: return nil
      }
    }

    static func schedule(
      id: String, hour: Int, minute: Int, weekdays: [Int], title: String, buttonText: String,
      url: String?
    ) async throws {
      let days = Set(weekdays).sorted().compactMap(weekday(iso:))
      let time = Alarm.Schedule.Relative.Time(hour: hour, minute: minute)
      let schedule = Alarm.Schedule.relative(
        .init(time: time, repeats: days.isEmpty ? .never : .weekly(days)))
      let radioButton = AlarmButton(
        text: LocalizedStringResource(stringLiteral: buttonText), textColor: .white,
        systemImageName: "radio")
      let alert = AlarmPresentation.Alert(
        title: LocalizedStringResource(stringLiteral: title),
        secondaryButton: radioButton,
        secondaryButtonBehavior: .custom)
      let attributes = AlarmAttributes<Metadata>(
        presentation: AlarmPresentation(alert: alert), metadata: Metadata(), tintColor: .red)
      let configuration = AlarmManager.AlarmConfiguration<Metadata>.alarm(
        schedule: schedule,
        attributes: attributes,
        secondaryIntent: OpenStationIntent(url: url ?? "linefm://play"))
      cancel(id: id)
      _ = try await manager.schedule(id: uuid(for: id), configuration: configuration)
    }

    static func cancel(id: String) {
      try? manager.cancel(id: uuid(for: id))
    }

    static func retain(ids: Set<String>) {
      let keep = Set(ids.map(uuid(for:)))
      let alarms = (try? manager.alarms) ?? []
      for alarm in alarms where !keep.contains(alarm.id) {
        try? manager.cancel(id: alarm.id)
      }
    }
  }

  /// "Radio" button of the alarm: brings the app to the foreground and opens
  /// the station deep link. Only `linefm://` links are followed.
  @available(iOS 26.1, *)
  struct OpenStationIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start radio"
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Link")
    var url: String

    init() {
      url = "linefm://play"
    }

    init(url: String) {
      self.url = url
    }

    @MainActor
    func perform() async throws -> some IntentResult {
      if let link = URL(string: url), link.scheme == "linefm" {
        UIApplication.shared.open(link, options: [:], completionHandler: nil)
      }
      return .result()
    }
  }
#endif
