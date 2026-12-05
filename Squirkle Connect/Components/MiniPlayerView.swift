import SwiftUI

/// Compact now-playing bar for the paired Cider, shown above the tab bar
struct MiniPlayerView: View {
    @ObservedObject var device: Device
    /// Called when the bar is tapped
    let onOpen: () -> Void

    @State private var track: MiniTrack?
    @State private var isPlaying: Bool = false
    @State private var isBusy: Bool = false
    /// Cached artwork for the shared widget snapshot, refreshed per track
    @State private var artworkData: Data?
    @State private var artworkTrackID: String?

    var body: some View {
        Group {
            if let track, device.isActive {
                VStack(spacing: 6) {
                    HStack(spacing: 12) {
                        AsyncImage(url: track.artworkURL) { image in
                            image
                                .resizable()
                                .scaledToFill()
                        } placeholder: {
                            Color.secondary.opacity(0.2)
                        }
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.subheadline)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Button {
                            Task { await togglePlay() }
                        } label: {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 18))
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.plain)
                        .disabled(isBusy)

                        Button {
                            Task { await next() }
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 16))
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.plain)
                        .disabled(isBusy)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    if track.duration > 0 {
                        ProgressView(value: min(max(track.position / track.duration, 0), 1))
                            .progressViewStyle(.linear)
                            .tint(Color.cider)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 6)
                    } else {
                        Spacer()
                            .frame(height: 4)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: onOpen)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 8)
                .padding(.bottom, 4)
            }
        }
        .task {
            while !Task.isCancelled {
                if device.isActive {
                    await refresh()
                } else {
                    track = nil
                }
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }

    @MainActor
    private func refresh() async {
        guard device.isActive else { return }

        var newTrack: MiniTrack?
        do {
            let data = try await device.sendRequest(endpoint: "playback/now-playing", method: "GET")
            if let dict = data as? [String: Any] {
                // v1 nests the track under "info"; v2 returns it directly
                let info = dict["info"] as? [String: Any] ?? dict
                newTrack = MiniTrack(info: info)
            }
        } catch {
            print("[MiniPlayer] now-playing: \(error)")
        }

        var newPlaying = isPlaying
        if device.useV2 {
            // v2 has no playback/is-playing; the state endpoint is the equivalent
            if let result = try? await device.sendRequest(endpoint: "playback/state", method: "GET"),
               let playing = result as? [String: Any],
               let state = playing["state"] as? String {
                newPlaying = state == "playing"
            }
        } else if let result = try? await device.sendRequest(endpoint: "playback/is-playing", method: "GET"),
                  let playing = result as? [String: Any],
                  let state = playing["is_playing"] as? Int {
            newPlaying = state == 1
        }

        if let newTrack { track = newTrack }
        isPlaying = newPlaying

        // Enforce a sleep timer armed from a widget or Shortcut
        if let end = SnapshotStore.current.sleepTimerEnd {
            if Date() >= end {
                if newPlaying {
                    let path = device.useV2 ? "playback/toggle" : "playback/playpause"
                    _ = try? await device.sendRequest(endpoint: path, method: "POST")
                }
                var cleared = SnapshotStore.current
                cleared.sleepTimerEnd = nil
                SnapshotStore.write(cleared, force: true)
                isPlaying = false
                newPlaying = false
            }
        }

        if let newTrack {
            await storeSnapshot(newTrack, isPlaying: newPlaying)
        }
    }

    /// Mirrors the mini player into the app group so the Home Screen widgets
    /// have something to render. Widgets cannot poll Cider themselves.
    @MainActor
    private func storeSnapshot(_ track: MiniTrack, isPlaying: Bool) async {
        var snapshot = SnapshotStore.current
        snapshot.deviceID = device.id
        snapshot.deviceName = device.friendlyName
        snapshot.title = track.title
        snapshot.artist = track.artist
        snapshot.duration = track.duration
        snapshot.position = track.position
        snapshot.isPlaying = isPlaying
        snapshot.updatedAt = .now

        if track.id != artworkTrackID {
            artworkTrackID = track.id
            artworkData = await Self.loadArtwork(from: track.artworkURL)
        }
        snapshot.artworkData = artworkData

        SnapshotStore.write(snapshot)
    }

    private static func loadArtwork(from url: URL?) async -> Data? {
        guard let url else { return nil }
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return data
    }

    @MainActor
    private func togglePlay() async {
        isBusy = true
        defer { isBusy = false }

        do {
            let path = device.useV2 ? "playback/toggle" : "playback/playpause"
            _ = try await device.sendRequest(endpoint: path, method: "POST")
            await refresh()
        } catch {
            print("[MiniPlayer] playpause: \(error)")
        }
    }

    @MainActor
    private func next() async {
        isBusy = true
        defer { isBusy = false }

        do {
            _ = try await device.sendRequest(endpoint: "playback/next", method: "POST")
            await refresh()
        } catch {
            print("[MiniPlayer] next: \(error)")
        }
    }
}

/// The few fields the mini player needs from Cider's now-playing reply
struct MiniTrack: Equatable {
    let id: String
    let title: String
    let artist: String
    let artworkURL: URL?
    let position: Double
    let duration: Double

    init?(info: [String: Any]) {
        guard let title = info["name"] as? String, !title.isEmpty else { return nil }

        let playParams = info["playParams"] as? [String: Any]
        self.id = playParams?["id"] as? String ?? title
        self.title = title
        self.artist = info["artistName"] as? String ?? ""
        self.position = Self.number(info["currentPlaybackTime"])
        self.duration = Self.number(info["durationInMillis"]) / 1000

        if let artwork = info["artwork"] as? [String: Any],
           let url = artwork["url"] as? String {
            self.artworkURL = URL(string: url
                .replacingOccurrences(of: "{w}", with: "100")
                .replacingOccurrences(of: "{h}", with: "100")
                .replacingOccurrences(of: "{f}", with: "jpg"))
        } else {
            self.artworkURL = nil
        }
    }

    /// Cider returns some numbers as integers and others as doubles
    private static func number(_ value: Any?) -> Double {
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String, let parsed = Double(value) { return parsed }
        return 0
    }
}
