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
        let (statusCode, _) = await device.sendRequest(endpoint: "playback/active")

        if statusCode == 200 {
            (_, _) = await device.sendRequest(endpoint: self.action.rawValue, method: "POST")

            let (_, data) = await device.sendRequest(endpoint: "playback/is-playing", method: "GET")
            if let jsonDict = data as? [String: Any] {
                self.device.isPlaying = jsonDict["is_playing"] as? Int == 1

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
            let (statusCode, _) = await device.sendRequest(endpoint: "playback/active")

            if statusCode == 200 {
                (_, _) = await device.sendRequest(endpoint: "playback/playpause", method: "POST")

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

        let (status, _) = await device.sendRequest(endpoint: "playback/\(command)", method: "POST")
        guard status == 200 else { return .result() }

        // Give Cider a moment before asking what is playing now
        try? await Task.sleep(for: .milliseconds(800))
        await refreshActivity(from: device)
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
        track.duration = (info["durationInMillis"] as? Double ?? 0) / 1000
        track.position = info["currentPlaybackTime"] as? Double ?? 0

        let (_, playing) = await device.sendRequest(endpoint: "playback/is-playing")
        let playingJSON = playing as? [String: Any]
        let flag = playingJSON?["is_playing"] ?? (playingJSON?["data"] as? [String: Any])?["is_playing"]
        track.isPlaying = (flag as? NSNumber)?.boolValue ?? old.isPlaying
        track.updatedAt = .now

        await activity.update(.init(state: .init(trackInfo: track), staleDate: nil))
    }
}
