import WidgetKit
import SwiftUI
import AppIntents

struct PlayerEntry: TimelineEntry {
    let date: Date
    let device: DeviceEntity?
    let playback: PlaybackSnapshot
}

struct PlayerProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PlayerEntry {
        PlayerEntry(date: .now, device: .placeholder, playback: .preview)
    }

    func snapshot(for configuration: WidgetDeviceConfiguration, in context: Context) async -> PlayerEntry {
        if context.isPreview { return placeholder(in: context) }
        return await entry(configuration)
    }

    func timeline(for configuration: WidgetDeviceConfiguration, in context: Context) async -> Timeline<PlayerEntry> {
        let entry = await entry(configuration)
        let playback = entry.playback

        // Try again when the song should be over. iOS may delay this.
        var wait: Double = 15 * 60
        if playback.isPlaying, playback.duration > playback.position {
            wait = min(max(playback.duration - playback.position + 2, 60), wait)
        }
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(wait)))
    }

    private func entry(_ configuration: WidgetDeviceConfiguration) async -> PlayerEntry {
        let device = WidgetDevices.resolve(configuration.device?.id.uuidString)
        let playback = await device?.snapshot() ?? PlaybackSnapshot()
        return PlayerEntry(date: .now, device: device, playback: playback)
    }
}

struct NowPlayingHomeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "com.dudebeast01.squirkleconnect.NowPlayingWidget", intent: WidgetDeviceConfiguration.self, provider: PlayerProvider()) { entry in
            NowPlayingWidgetView(entry: entry)
        }
        .configurationDisplayName("Now Playing")
        .description("What your Cider is playing")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct QuickControlsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "com.dudebeast01.squirkleconnect.QuickControlsWidget", intent: WidgetDeviceConfiguration.self, provider: PlayerProvider()) { entry in
            QuickControlsWidgetView(entry: entry)
        }
        .configurationDisplayName("Quick Controls")
        .description("Playback and volume buttons")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

private struct NowPlayingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PlayerEntry

    private var playback: PlaybackSnapshot { entry.playback }

    private var title: String {
        if entry.device == nil { return "No device" }
        if !playback.isOnline { return "Offline" }
        return playback.title ?? "Nothing playing"
    }

    private var subtitle: String {
        if entry.device == nil { return "Pair one in the app" }
        if !playback.isOnline || playback.title == nil { return entry.device?.name ?? "" }
        return playback.artist
    }

    var body: some View {
        Group {
            switch family {
                case .accessoryInline:
                    Label(playback.title ?? title, systemImage: playback.isPlaying ? "music.note" : "pause.fill")
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.headline).widgetAccentable()
                        Text(subtitle).font(.caption)
                        TransportButtons(entry: entry, size: .caption)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                case .systemSmall:
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .top) {
                            Artwork(data: playback.artwork, side: 56)
                            Spacer()
                            if let id = entry.device?.id.uuidString {
                                CommandButton(command: .playPause, symbol: playback.isPlaying ? "pause.fill" : "play.fill", deviceID: id)
                                    .font(.title2)
                            }
                        }
                        Spacer(minLength: 0)
                        titles
                    }
                case .systemLarge:
                    VStack(spacing: 8) {
                        Artwork(data: playback.artwork, side: 180)
                        titles
                        PlaybackProgress(playback: playback)
                        TransportButtons(entry: entry, size: .title)
                    }
                default:
                    HStack(spacing: 12) {
                        Artwork(data: playback.artwork, side: 104)
                        VStack(spacing: 8) {
                            titles
                            PlaybackProgress(playback: playback)
                            TransportButtons(entry: entry, size: .title2)
                        }
                    }
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct QuickControlsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PlayerEntry

    var body: some View {
        Group {
            if let device = entry.device {
                let id = device.id.uuidString
                let playSymbol = entry.playback.isPlaying ? "pause.fill" : "play.fill"

                switch family {
                    case .accessoryCircular:
                        ZStack {
                            AccessoryWidgetBackground()
                            CommandButton(command: .playPause, symbol: playSymbol, deviceID: id)
                                .font(.title2)
                        }
                    case .systemSmall:
                        VStack(spacing: 10) {
                            header(device)
                            TransportButtons(entry: entry, size: .title2)
                            volume(id)
                        }
                    default:
                        VStack(spacing: 14) {
                            header(device)
                            HStack {
                                CommandButton(command: .volumeDown, symbol: "speaker.minus.fill", deviceID: id)
                                TransportButtons(entry: entry, size: .title)
                                CommandButton(command: .volumeUp, symbol: "speaker.plus.fill", deviceID: id)
                            }
                            .font(.title3)
                        }
                }
            } else {
                Image(systemName: "desktopcomputer.trianglebadge.exclamationmark")
                    .font(.title2)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func header(_ device: DeviceEntity) -> some View {
        VStack(spacing: 2) {
            Text(entry.playback.isOnline ? entry.playback.title ?? "Nothing playing" : "Offline")
                .font(.headline)
            Text(device.name)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }

    private func volume(_ id: String) -> some View {
        HStack {
            CommandButton(command: .volumeDown, symbol: "speaker.minus.fill", deviceID: id)
            CommandButton(command: .volumeUp, symbol: "speaker.plus.fill", deviceID: id)
        }
    }
}

private struct CommandButton: View {
    let command: WidgetCommand
    let symbol: String
    let deviceID: String

    var body: some View {
        Button(intent: WidgetCommandIntent(command, deviceID: deviceID)) {
            Image(systemName: symbol)
                .frame(maxWidth: .infinity, minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(WidgetCommand.caseDisplayRepresentations[command]?.title ?? "Control"))
    }
}

private struct TransportButtons: View {
    let entry: PlayerEntry
    let size: Font

    var body: some View {
        if let id = entry.device?.id.uuidString {
            HStack {
                CommandButton(command: .previous, symbol: "backward.fill", deviceID: id)
                CommandButton(command: .playPause, symbol: entry.playback.isPlaying ? "pause.fill" : "play.fill", deviceID: id)
                CommandButton(command: .next, symbol: "forward.fill", deviceID: id)
            }
            .font(size)
        }
    }
}

private struct PlaybackProgress: View {
    let playback: PlaybackSnapshot

    var body: some View {
        if playback.duration > 0 {
            let position = min(max(playback.position, 0), playback.duration)
            // While playing, iOS advances the bar itself from these dates
            let start = playback.fetchedAt.addingTimeInterval(-position)

            Group {
                if playback.isPlaying {
                    ProgressView(timerInterval: start...start.addingTimeInterval(playback.duration), countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: position, total: playback.duration)
                }
            }
            .progressViewStyle(.linear)
            .tint(Color.cider)
        }
    }
}

private struct Artwork: View {
    let data: Data?
    let side: CGFloat

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .widgetAccentedRenderingMode(.fullColor)
                    .scaledToFill()
            } else {
                Image("Logo")
                    .resizable()
                    .widgetAccentedRenderingMode(.fullColor)
                    .scaledToFit()
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side / 8))
    }
}
