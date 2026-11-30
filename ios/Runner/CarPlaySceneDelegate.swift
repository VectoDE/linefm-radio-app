import CarPlay
import UIKit

/// CarPlay audio app (spec 2.2, decision 49): three tabs
/// favorite stations, stations, recently played. Tapping starts the station
/// in Dart and shows the Now Playing screen (controlled through
/// audio_service/MPRemoteCommandCenter).
///
/// Only works with the entitlement `com.apple.developer.carplay-audio`
/// (build switch `CARPLAY_ENABLED`, see `ios/README.md`). Without the
/// entitlement iOS never connects this scene; the code is then inactive.
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interfaceController: CPInterfaceController?
  private var tabBar: CPTabBarTemplate?
  private var lists: [CPListTemplate] = []

  // MARK: - CPTemplateApplicationSceneDelegate

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didConnect interfaceController: CPInterfaceController
  ) {
    self.interfaceController = interfaceController
    let channel = CarPlayChannel.shared
    channel.listener = self

    lists = makeLists()
    let tabBar = CPTabBarTemplate(templates: lists)
    self.tabBar = tabBar
    interfaceController.setRootTemplate(tabBar, animated: false, completion: nil)

    // If Dart is already running (phone app open), fetch the current menu
    // right away; otherwise it arrives with the first setMenu.
    channel.requestMenu()
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    if CarPlayChannel.shared.listener === self {
      CarPlayChannel.shared.listener = nil
    }
    self.interfaceController = nil
    tabBar = nil
    lists = []
  }

  // MARK: - Listen

  private func makeLists() -> [CPListTemplate] {
    let folders = CarPlayChannel.shared.folders
    let source = folders.isEmpty ? Self.placeholderFolders : folders
    return source.prefix(CPTabBarTemplate.maximumTabCount).map(makeList)
  }

  private func makeList(_ folder: CarPlayFolder) -> CPListTemplate {
    let template = CPListTemplate(title: folder.title, sections: [section(for: folder)])
    template.tabTitle = folder.title
    template.tabImage = UIImage(systemName: Self.symbol(for: folder.id))
    template.emptyViewTitleVariants = [Self.emptyTitle(for: folder.id)]
    template.emptyViewSubtitleVariants = Self.emptySubtitle(for: folder.id).map { [$0] } ?? []
    return template
  }

  private func section(for folder: CarPlayFolder) -> CPListSection {
    let now = CarPlayChannel.shared.nowPlaying
    let items: [CPListItem] = folder.stations.map { station in
      let isCurrent = now.slug == station.slug
      let item = CPListItem(
        text: station.title,
        detailText: isCurrent ? now.detailText : nil,
        image: UIImage(named: "station_\(station.slug)")
      )
      item.userInfo = station.slug
      item.isPlaying = isCurrent && now.playing
      item.playingIndicatorLocation = .trailing
      item.handler = { [weak self] _, completion in
        CarPlayChannel.shared.play(slug: station.slug) { started in
          if started { self?.showNowPlaying() }
          completion()
        }
      }
      return item
    }
    return CPListSection(items: items)
  }

  private func reloadLists() {
    let folders = CarPlayChannel.shared.folders
    guard !folders.isEmpty, let interfaceController else { return }
    // Same folders as before: only swap the contents (tab stays selected,
    // an open Now Playing stays in place).
    if folders.count == lists.count {
      for (template, folder) in zip(lists, folders) {
        template.tabTitle = folder.title
        template.updateSections([section(for: folder)])
      }
      tabBar?.updateTemplates(lists)
      return
    }
    lists = makeLists()
    let tabBar = CPTabBarTemplate(templates: lists)
    self.tabBar = tabBar
    interfaceController.setRootTemplate(tabBar, animated: false, completion: nil)
  }

  /// Track change: only set the detail text and playback marker of the
  /// existing items instead of rebuilding the lists (CarPlay throttles
  /// frequent template updates).
  private func updateNowPlayingItems() {
    let now = CarPlayChannel.shared.nowPlaying
    for template in lists {
      for section in template.sections {
        for case let item as CPListItem in section.items {
          let isCurrent = (item.userInfo as? String) == now.slug && now.slug != nil
          item.setDetailText(isCurrent ? now.detailText : nil)
          item.isPlaying = isCurrent && now.playing
        }
      }
    }
  }

  private func showNowPlaying() {
    guard let interfaceController else { return }
    let nowPlaying = CPNowPlayingTemplate.shared
    if interfaceController.topTemplate === nowPlaying { return }
    interfaceController.pushTemplate(nowPlaying, animated: true, completion: nil)
  }

  // MARK: - Texts and symbols

  private static var german: Bool {
    Locale.preferredLanguages.first?.lowercased().hasPrefix("de") ?? false
  }

  /// Until Dart delivers the menu (titles as in lib/l10n: browse*).
  private static var placeholderFolders: [CarPlayFolder] {
    [
      CarPlayFolder(
        id: "favorite_stations", title: german ? "Favoriten-Sender" : "Favorite stations",
        stations: []),
      CarPlayFolder(id: "stations", title: german ? "Stationen" : "Stations", stations: []),
      CarPlayFolder(
        id: "recent", title: german ? "Zuletzt gehört" : "Recently played", stations: []),
    ]
  }

  private static func symbol(for folderId: String) -> String {
    switch folderId {
    case "favorite_stations": return "star.fill"
    case "stations": return "radio"
    default: return "clock"
    }
  }

  private static func emptyTitle(for folderId: String) -> String {
    switch folderId {
    case "favorite_stations":
      return german ? "Noch keine Favoriten-Sender" : "No favorite stations yet"
    case "stations":
      return german ? "Sender werden geladen …" : "Loading stations …"
    default:
      return german ? "Noch nichts gehört" : "Nothing played yet"
    }
  }

  private static func emptySubtitle(for folderId: String) -> String? {
    switch folderId {
    case "favorite_stations":
      return german
        ? "Markiere Sender in der App mit dem Stern."
        : "Mark stations with the star in the app."
    default:
      return nil
    }
  }
}

extension CarPlaySceneDelegate: CarPlayChannelListener {
  func carPlayMenuDidChange() {
    reloadLists()
  }

  func carPlayNowPlayingDidChange() {
    updateNowPlayingItems()
  }
}
