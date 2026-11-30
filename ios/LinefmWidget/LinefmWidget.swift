import SwiftUI
import UIKit
import WidgetKit

/// Home screen widget (spec 2.2): station logo or cover, station,
/// title and artist. The app writes the data into the app group through
/// home_widget (`lib/services/widgets/home_widget_sync.dart`, `HomeWidgetKeys`).
/// Tapping opens `linefm://play?station=<slug>`.
/// An interactive play button (iOS 17 `AudioPlaybackIntent`) is v2.

struct LinefmProvider: TimelineProvider {
  func placeholder(in context: Context) -> LinefmEntry { .placeholder }

  func getSnapshot(in context: Context, completion: @escaping (LinefmEntry) -> Void) {
    completion(context.isPreview ? .placeholder : .load())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<LinefmEntry>) -> Void) {
    // The app triggers updates (WidgetCenter through home_widget);
    // additionally re-read every 30 minutes.
    let now = Date()
    let next = now.addingTimeInterval(30 * 60)
    completion(Timeline(entries: [.load(date: now)], policy: .after(next)))
  }
}

struct LinefmWidget: Widget {
  let kind = "LinefmWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: LinefmProvider()) { entry in
      LinefmWidgetView(entry: entry)
    }
    .configurationDisplayName("LINEFM Radio")
    .description(
      Locale.preferredLanguages.first?.lowercased().hasPrefix("de") == true
        ? "Sender und aktueller Titel."
        : "Station and current track."
    )
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

@main
struct LinefmWidgetBundle: WidgetBundle {
  var body: some Widget {
    LinefmWidget()
  }
}
