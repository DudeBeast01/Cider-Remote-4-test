// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents
import UIKit

/// Recently played tiles. Tapping one starts it on Cider without opening the app.
struct RecentlyPlayedWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.RecentlyPlayedWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingProvider()) { entry in
            RecentlyPlayedWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Recently Played")
        .description("Jump back into the music you played last")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct RecentlyPlayedWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NowPlayingEntry

    private var snapshot: NowPlayingSnapshot { entry.snapshot }
    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 8), count: family == .systemLarge ? 4 : 3) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Recently Played", systemImage: "clock.arrow.circlepath")
                .font(.caption.bold())
                .foregroundStyle(Color.cider)

            if snapshot.recent.isEmpty {
                Text("Play something to see it here")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else if let device = entry.device {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(snapshot.recent.prefix(family == .systemLarge ? 8 : 3)) { tile in
                        Button(intent: PlayHrefIntent(device: device, href: tile.href)) {
                            VStack(alignment: .leading, spacing: 3) {
                                Group {
                                    if let data = tile.artworkData, let image = UIImage(data: data) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        Color.secondary.opacity(0.15)
                                    }
                                }
                                .frame(height: family == .systemLarge ? 62 : 54)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                                Text(tile.title)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer(minLength: 0)
            } else {
                Text("No Cider device selected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
