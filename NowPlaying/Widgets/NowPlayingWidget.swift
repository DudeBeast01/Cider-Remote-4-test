// Made by Lumaa

import SwiftUI
import WidgetKit

struct NowPlayingEntry: TimelineEntry {
    let date: Date
    let snapshot: NowPlayingSnapshot
    let device: DeviceEntity?
}

struct NowPlayingProvider: TimelineProvider {
    func placeholder(in context: Context) -> NowPlayingEntry {
        NowPlayingEntry(date: .now, snapshot: .empty, device: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (NowPlayingEntry) -> Void) {
        let snapshot = SnapshotStore.current
        let device = DeviceQuery().loadDevices().first { $0.id == snapshot.deviceID }
        completion(NowPlayingEntry(date: .now, snapshot: snapshot, device: device))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NowPlayingEntry>) -> Void) {
        let snapshot = SnapshotStore.current
        let device = DeviceQuery().loadDevices().first { $0.id == snapshot.deviceID }
        let entry = NowPlayingEntry(date: .now, snapshot: snapshot, device: device)
        // The app reloads timelines whenever the snapshot changes; this is just a
        // slow fallback so the widget never shows stale data for long.
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30 * 60))))
    }
}

struct NowPlayingWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.NowPlayingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NowPlayingProvider()) { entry in
            NowPlayingWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Now Playing")
        .description("Whatever Cider is playing right now")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct NowPlayingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NowPlayingEntry

    private var snapshot: NowPlayingSnapshot { entry.snapshot }
    private var device: DeviceEntity? { entry.device }

    var body: some View {
        if snapshot.hasTrack, let device {
            content(device)
        } else {
            empty
        }
    }

    @ViewBuilder
    private func content(_ device: DeviceEntity) -> some View {
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 6) {
                NowPlayingWidgetStyle.artwork(snapshot, side: 40)
                Text(snapshot.title)
                    .font(.caption.bold())
                    .lineLimit(1)
                Text(snapshot.artist)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(URL(string: "squirkle://open"))

        case .systemLarge:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    NowPlayingWidgetStyle.artwork(snapshot, side: 64)
                    NowPlayingWidgetStyle.titles(snapshot)
                    Image(systemName: "music.note")
                        .font(.caption)
                        .foregroundStyle(Color.cider)
                }
                NowPlayingWidgetStyle.progress(snapshot)
                HStack {
                    Spacer()
                    NowPlayingWidgetStyle.controls(device, snapshot)
                    Spacer()
                }
            }
            .widgetURL(URL(string: "squirkle://open"))

        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    NowPlayingWidgetStyle.artwork(snapshot, side: 52)
                    NowPlayingWidgetStyle.titles(snapshot)
                }
                NowPlayingWidgetStyle.progress(snapshot)
                NowPlayingWidgetStyle.controls(device, snapshot)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .widgetURL(URL(string: "squirkle://open"))
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: "music.note")
                .font(.title2)
                .foregroundStyle(Color.cider)
            Text("Nothing playing")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(URL(string: "squirkle://open"))
    }
}