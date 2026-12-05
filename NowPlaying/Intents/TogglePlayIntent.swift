// Made by Lumaa

import Foundation
import WidgetKit
import AppIntents
import ActivityKit
import UIKit

struct TogglePlayIntent: AppIntent, SetValueIntent {
    static var title: LocalizedStringResource = "Play/Pause a Cider instance"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Allows you press play or press pause in an active Cider instance")

    @Parameter(title: "Action", default: PlaybackEnum.toggle, requestValueDialog: IntentDialog(stringLiteral: "Playback Action"))
    var action: PlaybackEnum

    @Parameter(title: "Device", requestValueDialog: IntentDialog(stringLiteral: "What Cider device do you want to use?"))
    var device: DeviceEntity

    @Parameter(title: "Playing")
    var value: Bool

    init() {}

    init(device: DeviceEntity) {
        self.device = device
    }

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$action) the current track on \(\.$device)")
    }

    func perform() async throws -> some IntentResult {
        let check = device.useV2 ? "playback/state" : "playback/active"
        let (statusCode, _) = await device.sendRequest(endpoint: check)

        if statusCode == 200 {
            let toggle = device.useV2 ? "playback/toggle" : "playback/playpause"
            (_, _) = await device.sendRequest(endpoint: toggle, method: "POST")

            let (_, data) = await device.sendRequest(endpoint: device.useV2 ? "playback/state" : "playback/is-playing")
            if let jsonDict = data as? [String: Any] {
                if device.useV2 {
                    self.device.isPlaying = jsonDict["state"] as? String == "playing"
                } else {
                    self.device.isPlaying = (jsonDict["is_playing"] as? NSNumber)?.boolValue ?? false
                }
                await LiveControlIntent.refreshSnapshot(from: device, isPlaying: self.device.isPlaying)

                if #available(iOS 18.0, *) {
                    ControlCenter.shared.reloadControls(ofKind: "com.dudebeast01.squirkleconnect.PlayPauseControl")
                }
            }
            return .result()
        } else {
            self.device.isPlaying = false
            print("[AppIntent] - No toggle \(statusCode)")
        }
        return .result()
    }
}

/// This is the exact same as ``TogglePlayIntent`` but used in the ``NowPlayingLiveActivity``
struct TogglePlayButtonIntent: AppIntent {
    static var title: LocalizedStringResource = "Play/Pause a Cider instance"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Allows you press play or press pause in an active Cider instance")

    static var isDiscoverable: Bool = false

    static var parameterSummary: some ParameterSummary {
        Summary("Toggle play/pause on Cider")
    }

    var device: DeviceEntity?

    func perform() async throws -> some IntentResult {
        guard let devices = await self.getDevices() else { return .result() }

        for device in devices {
            let check = device.useV2 ? "playback/state" : "playback/active"
            let (statusCode, _) = await device.sendRequest(endpoint: check)

            if statusCode == 200 {
                let toggle = device.useV2 ? "playback/toggle" : "playback/playpause"
                (_, _) = await device.sendRequest(endpoint: toggle, method: "POST")

                if #available(iOS 18.0, *) {
                    ControlCenter.shared.reloadControls(ofKind: "com.dudebeast01.squirkleconnect.PlayPauseControl")
                }

                return .result()
            } else {
                print("[AppIntent] - No toggle \(statusCode)")
            }
        }

        return .result()
    }

    private func getDevices() async -> [DeviceEntity]? {
        if let device {
            return [device]
        } else {
            return try? await DeviceQuery().suggestedEntities()
        }
    }
}

/// Play/pause button used by the Home Screen widgets. A plain `AppIntent` so it
/// can run from the widget extension without needing a Live Activity.
struct WidgetPlayPauseIntent: AppIntent {
    static var title: LocalizedStringResource = "Play or pause Cider"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Toggle playback on a Cider device")
    static var isDiscoverable: Bool = false

    @Parameter(title: "Device ID")
    var deviceID: String

    init() {}

    init(deviceID: String) {
        self.deviceID = deviceID
    }

    func perform() async throws -> some IntentResult {
        let devices = try await DeviceQuery().suggestedEntities()
        guard let device = devices.first(where: { $0.id.uuidString == deviceID }) else { return .result() }

        let path = device.useV2 ? "playback/toggle" : "playback/playpause"
        _ = await device.sendRequest(endpoint: path, method: "POST")

        try? await Task.sleep(for: .milliseconds(600))
        await LiveControlIntent.refreshSnapshot(from: device)
        return .result()
    }
}

enum LiveArtwork {
    /// Shrinks artwork until it fits inside a Live Activity update
    static func thumbnail(from data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1

        for (side, quality) in [(96.0, 0.5), (96.0, 0.25), (72.0, 0.25), (56.0, 0.2), (40.0, 0.1)] {
            let size = CGSize(width: side, height: side)
            let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: quality) { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            if jpeg.count <= 2000 { return jpeg }
        }
        return nil
    }
}

/// Previous, play/pause and next buttons on the Live Activity. Runs in the app's process.
struct LiveControlIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Control Cider playback"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Command")
    var command: String

    @Parameter(title: "Device ID")
    var deviceID: String

    init() {}

    init(command: String, deviceID: String) {
        self.command = command
        self.deviceID = deviceID
    }

    func perform() async throws -> some IntentResult {
        let devices = try await DeviceQuery().suggestedEntities()
        guard let device = devices.first(where: { $0.id.uuidString == deviceID }) else { return .result() }

        let path: String
        if command == "playpause" {
            path = device.useV2 ? "playback/toggle" : "playback/playpause"
        } else {
            path = "playback/\(command)"
        }
        let (status, _) = await device.sendRequest(endpoint: path, method: "POST")
        guard status == 200 else { return .result() }

        // Give Cider a moment before asking what is playing now
        try? await Task.sleep(for: .milliseconds(800))
        await refreshActivity(from: device)
        await Self.refreshSnapshot(from: device)
        return .result()
    }

    private func refreshActivity(from device: DeviceEntity) async {
        guard let activity = Activity<NowPlayingLiveActivity.NowPlayingAttributes>.activities.first else { return }

        let (_, response) = await device.sendRequest(endpoint: "playback/now-playing")
        let json = response as? [String: Any]
        guard let info = (json?["info"] ?? json?["data"]) as? [String: Any],
              let title = info["name"] as? String else { return }

        let old = activity.content.state.trackInfo
        let artist = info["artistName"] as? String ?? ""
        let isSameSong = old.title == title && old.artist == artist
        let template = (info["artwork"] as? [String: Any])?["url"] as? String
        let artworkURL = template.flatMap {
            URL(string: $0.replacingOccurrences(of: "{w}", with: "200").replacingOccurrences(of: "{h}", with: "200"))
        }

        var track = LiveActivityManager.DisplayingTrack(title: title, artist: artist, artworkURL: artworkURL)
        if isSameSong {
            track.thumbnail = old.thumbnail
        } else if let artworkURL, let (data, _) = try? await URLSession.shared.data(from: artworkURL) {
            track.thumbnail = LiveArtwork.thumbnail(from: data)
        }
        track.duration = Self.number(info["durationInMillis"]) / 1000
        track.position = Self.number(info["currentPlaybackTime"])

        let (_, playing) = await device.sendRequest(endpoint: device.useV2 ? "playback/state" : "playback/is-playing")
        let playingJSON = playing as? [String: Any]
        if device.useV2, let state = playingJSON?["state"] as? String {
            track.isPlaying = state == "playing"
        } else if let flag = playingJSON?["is_playing"] as? NSNumber {
            track.isPlaying = flag.boolValue
        }
        track.updatedAt = .now

        await activity.update(.init(state: .init(trackInfo: track), staleDate: nil))
    }

    /// Re-reads what Cider is playing and writes the widget snapshot. Widgets
    /// can't poll, so the app process refreshes this after every intent.
    static func refreshSnapshot(from device: DeviceEntity, isPlaying: Bool? = nil) async {
        let (_, response) = await device.sendRequest(endpoint: "playback/now-playing")
        let root = response as? [String: Any]
        let info = (root?["data"] as? [String: Any]) ?? root
        guard let info, let title = info["name"] as? String else { return }

        let template = (info["artwork"] as? [String: Any])?["url"] as? String
        let artworkURL = template.flatMap {
            URL(string: $0.replacingOccurrences(of: "{w}", with: "400").replacingOccurrences(of: "{h}", with: "400"))
        }
        var artworkData: Data?
        if let artworkURL, let (data, _) = try? await URLSession.shared.data(from: artworkURL) {
            artworkData = LiveArtwork.thumbnail(from: data)
        }

        var snapshot = SnapshotStore.current
        snapshot.deviceID = device.id
        snapshot.deviceName = device.name
        snapshot.title = title
        snapshot.artist = info["artistName"] as? String ?? ""
        snapshot.artworkData = artworkData
        snapshot.duration = number(info["durationInMillis"]) / 1000
        snapshot.position = number(info["currentPlaybackTime"])
        snapshot.updatedAt = .now
        if let isPlaying {
            snapshot.isPlaying = isPlaying
        } else {
            let (_, playing) = await device.sendRequest(endpoint: device.useV2 ? "playback/state" : "playback/is-playing")
            if device.useV2 {
                if let state = (playing as? [String: Any])?["state"] as? String {
                    snapshot.isPlaying = state == "playing"
                }
            } else if let flag = (playing as? [String: Any])?["is_playing"] as? NSNumber {
                snapshot.isPlaying = flag.boolValue
            }
        }
        SnapshotStore.write(snapshot)
    }

    private static func number(_ value: Any?) -> Double {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String, let parsed = Double(value) { return parsed }
        return 0
    }
}
