// Made by Lumaa

import SwiftUI
import WidgetKit

/// The next few songs queued in Cider.
struct QueueWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.QueueWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingProvider()) { entry in
            QueueWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Up Next")
        .description("Peek at the next songs in your Cider queue")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct QueueWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NowPlayingEntry

    private var snapshot: NowPlayingSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Up Next", systemImage: "text.line.first.and.arrowtriangle.forward")
                .font(.caption.bold())
                .foregroundStyle(Color.cider)

            if snapshot.queue.isEmpty {
                Text("The queue is empty")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            } else {
                ForEach(Array(snapshot.queue.prefix(family == .systemLarge ? 5 : 3).enumerated()), id: \.offset) { index, track in
                    HStack(spacing: 8) {
                        Text("\(index + 1)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 14, alignment: .trailing)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.title)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 0)

                        if track.duration > 0 {
                            Text(Self.time(track.duration))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "squirkle://open"))
    }

    private static func time(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
