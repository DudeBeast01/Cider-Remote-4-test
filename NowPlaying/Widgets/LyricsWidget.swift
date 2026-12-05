// Made by Lumaa

import SwiftUI
import WidgetKit

/// A glance at the lyric that is playing right now.
struct LyricsWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.LyricsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingProvider()) { entry in
            LyricsWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Lyrics")
        .description("See the current lyric line without unlocking your phone")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct LyricsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NowPlayingEntry

    private var snapshot: NowPlayingSnapshot { entry.snapshot }

    private var activeIndex: Int? {
        guard !snapshot.lyrics.isEmpty else { return nil }
        return snapshot.lyrics.lastIndex { $0.timestamp <= snapshot.position + 0.2 }
    }

    private var activeLine: SnapshotLyric? {
        guard let activeIndex else { return nil }
        return snapshot.lyrics[activeIndex]
    }

    private var upcomingLines: [SnapshotLyric] {
        guard let activeIndex else { return [] }
        let start = snapshot.lyrics.index(after: activeIndex)
        guard start < snapshot.lyrics.count else { return [] }
        return Array(snapshot.lyrics[start...].prefix(family == .systemLarge ? 3 : 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                NowPlayingWidgetStyle.artwork(snapshot, side: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(snapshot.title)
                        .font(.caption.bold())
                        .lineLimit(1)
                    Text(snapshot.artist)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            if let activeLine {
                Text(activeLine.text)
                    .font(family == .systemSmall ? .subheadline.bold() : .title3.bold())
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .animation(.easeInOut, value: activeLine.text)

                ForEach(Array(upcomingLines.enumerated()), id: \.offset) { _, line in
                    Text(line.text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                Text(snapshot.hasTrack ? "No lyrics for this song" : "Nothing playing")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "squirkle://open"))
    }
}
