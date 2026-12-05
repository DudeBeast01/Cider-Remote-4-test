import WidgetKit
import SwiftUI
import AppIntents

struct DeviceStatus: Identifiable {
    let device: DeviceEntity
    let playback: PlaybackSnapshot

    var id: UUID { device.id }

    var summary: String {
        if !playback.isOnline { return "Offline" }
        guard let title = playback.title else { return "Online" }
        return playback.isPlaying ? title : "Paused · \(title)"
    }
}

struct DeviceStatusEntry: TimelineEntry {
    let date: Date
    let statuses: [DeviceStatus]
    let selected: UUID?
}

struct DeviceStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> DeviceStatusEntry {
        DeviceStatusEntry(date: .now, statuses: [DeviceStatus(device: .placeholder, playback: .preview)], selected: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DeviceStatusEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task { completion(await Self.entry()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DeviceStatusEntry>) -> Void) {
        Task {
            let entry = await Self.entry()
            completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }

    private static func entry() async -> DeviceStatusEntry {
        let selected = WidgetDevices.selected()?.id
        // Selected device first, so it is always visible. Large widgets fit five.
        let devices = WidgetDevices.all()
        let ordered = Array((devices.filter { $0.id == selected } + devices.filter { $0.id != selected }).prefix(5))

        let statuses = await withTaskGroup(of: (Int, DeviceStatus).self) { group in
            for (index, device) in ordered.enumerated() {
                group.addTask {
                    (index, DeviceStatus(device: device, playback: await device.snapshot(includeArtwork: false)))
                }
            }
            var found: [(Int, DeviceStatus)] = []
            for await status in group { found.append(status) }
            return found.sorted { $0.0 < $1.0 }.map { $0.1 }
        }
        return DeviceStatusEntry(date: .now, statuses: statuses, selected: selected)
    }
}

struct DeviceStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.dudebeast01.squirkleconnect.DeviceStatusWidget", provider: DeviceStatusProvider()) { entry in
            DeviceStatusWidgetView(entry: entry)
        }
        .configurationDisplayName("Devices")
        .description("See which Ciders are online and pick one for your widgets")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular])
    }
}

private struct DeviceStatusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DeviceStatusEntry

    private var rows: Int {
        switch family {
            case .systemLarge: 5
            default: 2
        }
    }

    var body: some View {
        Group {
            if family == .accessoryCircular {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Image(systemName: "desktopcomputer")
                        Text("\(entry.statuses.filter { $0.playback.isOnline }.count)/\(entry.statuses.count)")
                            .font(.caption2)
                    }
                }
            } else if entry.statuses.isEmpty {
                Text("Pair a device in Squirkle Connect")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            } else {
                VStack(spacing: 10) {
                    ForEach(entry.statuses.prefix(rows)) { status in
                        row(status)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func row(_ status: DeviceStatus) -> some View {
        Button(intent: SelectDeviceIntent(deviceID: status.id.uuidString)) {
            HStack(spacing: 8) {
                Circle()
                    .fill(status.playback.isOnline ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(status.device.name).font(.subheadline.bold())
                    Text(status.summary).font(.caption).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if status.id == entry.selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.cider)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
