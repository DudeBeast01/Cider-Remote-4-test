// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents

struct DeviceStatusEntry: TimelineEntry {
    let date: Date
    let devices: [DeviceEntity]
    let selectedID: UUID?
}

struct DeviceStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> DeviceStatusEntry {
        DeviceStatusEntry(date: .now, devices: [.placeholder], selectedID: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (DeviceStatusEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DeviceStatusEntry>) -> Void) {
        // Devices change state in the app, which reloads this widget. The half
        // hour fallback just keeps it from going stale forever.
        completion(Timeline(entries: [entry()], policy: .after(Date().addingTimeInterval(30 * 60))))
    }

    private func entry() -> DeviceStatusEntry {
        let snapshot = SnapshotStore.current
        let selected = UserDefaults.main.string(forKey: "homeDeviceID").flatMap(UUID.init(uuidString:))
        return DeviceStatusEntry(
            date: .now,
            devices: DeviceQuery().loadDevices(),
            selectedID: selected ?? snapshot.deviceID
        )
    }
}

/// Every paired Cider at a glance. Tap one to make it the device Home and the
/// widgets play on.
struct DeviceStatusWidget: Widget {
    let kind = "com.dudebeast01.squirkleconnect.DeviceStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DeviceStatusProvider()) { entry in
            DeviceStatusWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Cider Devices")
        .description("See which Cider computers are paired and pick where music plays")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DeviceStatusWidgetView: View {
    let entry: DeviceStatusEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Cider", systemImage: "desktopcomputer")
                .font(.caption.bold())
                .foregroundStyle(Color.cider)

            if entry.devices.isEmpty {
                Text("No devices paired")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entry.devices.prefix(4)) { device in
                    Button(intent: SwitchDeviceIntent(device: device)) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(device.isActive ? Color.green : Color.secondary.opacity(0.4))
                                .frame(width: 7, height: 7)
                            Text(device.name)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            if device.id == entry.selectedID {
                                Image(systemName: "checkmark")
                                    .font(.caption2)
                                    .foregroundStyle(Color.cider)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
