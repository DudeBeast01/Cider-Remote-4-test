// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents
import UIKit

/// Full-bleed album artwork with the track text overlaid. Cheap and looks great.
struct NowPlayingPhotoWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.NowPlayingPhotoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingProvider()) { entry in
            NowPlayingPhotoWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.black }
        }
        .configurationDisplayName("Album Art")
        .description("Let the current album fill your Home Screen")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct NowPlayingPhotoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NowPlayingEntry

    private var snapshot: NowPlayingSnapshot { entry.snapshot }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            artwork

            LinearGradient(
                colors: [.clear, .black.opacity(0.15), .black.opacity(0.75)],
                startPoint: .center,
                endPoint: .bottom
            )

            tallCopy
        }
        .widgetURL(URL(string: "squirkle://open"))
    }

    @ViewBuilder
    private var artwork: some View {
        if let data = snapshot.artworkData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color.cider.opacity(0.35)
                Image(systemName: "music.note")
                    .font(.system(size: 52))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    private var tallCopy: some View {
        VStack(alignment: .leading, spacing: 3) {
            if snapshot.hasTrack {
                Text(snapshot.title)
                    .font(family == .systemSmall ? .headline : .title3.bold())
                    .lineLimit(1)
                Text(snapshot.artist)
                    .font(family == .systemSmall ? .caption : .subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            } else {
                Text("Nothing playing")
                    .font(.headline)
            }
        }
        .foregroundStyle(.white)
        .padding(14)
    }
}
