// Made by Lumaa
//
// App-side copy of the widget snapshot model. The widget extension cannot share
// source with the app target (its `NowPlaying` folder is extension-only), so the
// Codable shape is duplicated here. Keep this file in sync with
// `NowPlaying/Data/NowPlayingSnapshot.swift`.

import Foundation
import WidgetKit

/// The last known playback state, shared with the widget extension through the
/// app group. Widgets can't hold a live connection, so they render this snapshot
/// and refresh it whenever the app writes a new one.
struct NowPlayingSnapshot: Codable, Equatable {
    var deviceID: UUID
    var deviceName: String
    var title: String
    var artist: String
    var artworkData: Data?
    var duration: Double
    var position: Double
    var isPlaying: Bool
    var updatedAt: Date
    var queue: [SnapshotTrack]
    var lyrics: [SnapshotLyric]
    /// When set, playback should pause at this instant (sleep timer)
    var sleepTimerEnd: Date?
    /// Recently played tiles, most recent first
    var recent: [SnapshotTile]

    static let empty = NowPlayingSnapshot(
        deviceID: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
        deviceName: "",
        title: "",
        artist: "",
        artworkData: nil,
        duration: 0,
        position: 0,
        isPlaying: false,
        updatedAt: .distantPast,
        queue: [],
        lyrics: [],
        sleepTimerEnd: nil,
        recent: []
    )

    var hasTrack: Bool { !title.isEmpty }

    /// Cheap identity of the fields widgets render. Position ticks every few
    /// seconds and should not force a WidgetKit reload on their own.
    var revision: String {
        "\(title)|\(artist)|\(isPlaying)|\(duration)|\(queue.count)|\(lyrics.count)|\(recent.count)|\(sleepTimerEnd?.timeIntervalSince1970 ?? 0)|\(artworkData?.count ?? 0)"
    }
}

struct SnapshotTrack: Codable, Equatable {
    let id: String
    let title: String
    let artist: String
    let duration: Double
}

struct SnapshotLyric: Codable, Equatable {
    let text: String
    let timestamp: Double
}

struct SnapshotTile: Codable, Equatable, Identifiable {
    let id: String
    let href: String
    let title: String
    let subtitle: String
    let artworkData: Data?
}

enum SnapshotStore {
    static let key = "nowPlayingSnapshot"

    static var shared: UserDefaults {
        UserDefaults(suiteName: "group.com.dudebeast01.squirkleconnect") ?? .standard
    }

    static var current: NowPlayingSnapshot {
        guard let data = shared.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(NowPlayingSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    /// Persists the snapshot and asks WidgetKit to reload when something widgets
    /// actually show changed. `force` reloads even when nothing changed.
    static func write(_ snapshot: NowPlayingSnapshot, force: Bool = false) {
        let previous = current
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        shared.set(data, forKey: key)

        if force || snapshot.revision != previous.revision {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
