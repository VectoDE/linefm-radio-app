import Flutter
import Foundation

/// A station in the CarPlay menu (from `AutoMenuFolder.toJson()` in Dart).
struct CarPlayStation: Equatable {
  let id: String
  let slug: String
  let title: String
  let logoUrl: String?
}

/// A folder of the car menu (favorite stations, stations, recently played).
struct CarPlayFolder: Equatable {
  let id: String
  let title: String
  let stations: [CarPlayStation]
}

/// What is playing right now (Dart method `nowPlaying`).
struct CarPlayNowPlaying: Equatable {
  let slug: String?
  let station: String?
  let title: String?
  let artist: String?
  let playing: Bool

  static let empty = CarPlayNowPlaying(
    slug: nil, station: nil, title: nil, artist: nil, playing: false)

  /// Detail text for the current station: "Artist - Title".
  var detailText: String? {
    switch (artist?.isEmpty == false ? artist : nil, title?.isEmpty == false ? title : nil) {
    case let (a?, t?): return "\(a) – \(t)"
    case let (nil, t?): return t
    case let (a?, nil): return a
    default: return nil
    }
  }
}

protocol CarPlayChannelListener: AnyObject {
  func carPlayMenuDidChange()
  func carPlayNowPlayingDidChange()
}

/// Native side of the channel `de.linefm.app/carplay`. Contract: doc comment in
/// `lib/platform/carplay_bridge.dart`.
///
/// Keeps the latest state of menu and current track, so that a CarPlay scene
/// that connects later can show something right away.
final class CarPlayChannel {
  static let shared = CarPlayChannel()
  static let channelName = "de.linefm.app/carplay"

  private var channel: FlutterMethodChannel?
  private(set) var folders: [CarPlayFolder] = []
  private(set) var nowPlaying = CarPlayNowPlaying.empty
  weak var listener: CarPlayChannelListener?

  private init() {}

  func attach(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    self.channel = channel
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setMenu":
      updateMenu(call.arguments)
      result(nil)
    case "nowPlaying":
      updateNowPlaying(call.arguments)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Fetches the menu actively (e.g. when the CarPlay scene connects). If Dart
  /// is not running yet, the menu arrives later through `setMenu`.
  func requestMenu() {
    channel?.invokeMethod("getMenu", arguments: nil) { [weak self] value in
      guard let self, !(value is FlutterError), (value as? NSObject) !== FlutterMethodNotImplemented
      else { return }
      self.updateMenu(value)
    }
  }

  /// Starts a station in Dart. `completion(true)` if Dart accepted the
  /// start.
  func play(slug: String, completion: @escaping (Bool) -> Void) {
    guard let channel else {
      completion(false)
      return
    }
    channel.invokeMethod("play", arguments: ["slug": slug]) { value in
      completion((value as? Bool) ?? false)
    }
  }

  private func updateMenu(_ arguments: Any?) {
    guard let parsed = Self.parseFolders(arguments) else { return }
    if parsed == folders { return }
    folders = parsed
    listener?.carPlayMenuDidChange()
  }

  private func updateNowPlaying(_ arguments: Any?) {
    let map = arguments as? [String: Any] ?? [:]
    let next = CarPlayNowPlaying(
      slug: map["slug"] as? String,
      station: map["station"] as? String,
      title: map["title"] as? String,
      artist: map["artist"] as? String,
      playing: map["playing"] as? Bool ?? false
    )
    if next == nowPlaying { return }
    nowPlaying = next
    listener?.carPlayNowPlayingDidChange()
  }

  /// `{folders: [{id, title, stations: [{id, slug, title, logoAsset, logoUrl}]}]}`.
  static func parseFolders(_ arguments: Any?) -> [CarPlayFolder]? {
    guard let map = arguments as? [String: Any],
      let rawFolders = map["folders"] as? [[String: Any]]
    else { return nil }
    return rawFolders.compactMap { raw in
      guard let id = raw["id"] as? String, let title = raw["title"] as? String else {
        return nil
      }
      let stations = (raw["stations"] as? [[String: Any]] ?? []).compactMap {
        s -> CarPlayStation? in
        guard let slug = s["slug"] as? String, let name = s["title"] as? String else {
          return nil
        }
        return CarPlayStation(
          id: s["id"] as? String ?? slug,
          slug: slug,
          title: name,
          logoUrl: s["logoUrl"] as? String
        )
      }
      return CarPlayFolder(id: id, title: title, stations: stations)
    }
  }
}
