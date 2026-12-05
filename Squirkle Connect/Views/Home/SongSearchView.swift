import SwiftUI

/// Search Apple Music's catalog for songs and play them on the paired Cider
struct SongSearchView: View {
    @ObservedObject var device: Device

    @State private var query: String = ""
    @State private var results: [SearchSong] = []
    @State private var isSearching: Bool = false
    @State private var storefront: String = "us"
    @State private var playFailed: Bool = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)

                    TextField("Songs, artists...", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)

                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !device.isActive {
                Text("Open Cider on your computer to search.")
                    .foregroundStyle(.secondary)
            } else if isSearching {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if results.isEmpty {
                Text(query.isEmpty
                     ? "Search for a song to play it in Cider."
                     : "No songs found for \"\(query)\".")
                    .foregroundStyle(.secondary)
            } else {
                Section("Songs") {
                    ForEach(results) { song in
                        Button {
                            Task { await play(song) }
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: song.artworkURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color.secondary.opacity(0.2)
                                }
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 6))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(song.title)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                    Text(song.artist)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .task(id: query) {
            await search()
        }
        .task {
            if let result = try? await device.runAppleMusicAPI(path: "/v1/me/storefront?limit=1"),
               let data = result as? [[String: Any]],
               let id = data.first?["id"] as? String {
                storefront = id
            }
        }
        .alert("Couldn't Play", isPresented: $playFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Cider on \(device.friendlyName) didn't accept that song.")
        }
    }

    @MainActor
    private func search() async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            results = []
            return
        }

        // Debounce while typing
        do {
            try await Task.sleep(for: .milliseconds(350))
        } catch {
            return
        }
        guard !Task.isCancelled, device.isActive,
              let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return }

        isSearching = true
        defer { isSearching = false }

        let response = try? await device.runAppleMusicAPI(path: "/v1/catalog/\(storefront)/search?term=\(encoded)&types=songs&limit=25")
        let responseDict = response as? [String: Any]
        let resultsDict = responseDict?["results"] as? [String: Any]
            ?? (responseDict?["data"] as? [String: Any])?["results"] as? [String: Any]
        let songs = (resultsDict?["songs"] as? [String: Any])?["data"] as? [[String: Any]] ?? []

        guard !Task.isCancelled else { return }
        results = songs.compactMap { SearchSong(json: $0) }
    }

    @MainActor
    private func play(_ song: SearchSong) async {
        do {
            let path = device.useV2 ? "playback/play-href" : "playback/play-item-href"
            _ = try await device.sendRequest(endpoint: path, method: "POST", body: ["href": song.href])
        } catch {
            print("Error playing \(song.href): \(error)")
            playFailed = true
        }
    }
}

/// A song returned by catalog search
struct SearchSong: Identifiable {
    let id: String
    let href: String
    let title: String
    let artist: String
    let artworkURL: URL?

    init?(json: [String: Any]) {
        guard let id = json["id"] as? String,
              let href = json["href"] as? String,
              let attributes = json["attributes"] as? [String: Any],
              let title = attributes["name"] as? String else { return nil }

        self.id = id
        self.href = href
        self.title = title
        self.artist = attributes["artistName"] as? String ?? ""

        let template = (attributes["artwork"] as? [String: Any])?["url"] as? String
        self.artworkURL = template.flatMap {
            URL(string: $0
                .replacingOccurrences(of: "{w}", with: "100")
                .replacingOccurrences(of: "{h}", with: "100")
                .replacingOccurrences(of: "{f}", with: "jpg"))
        }
    }
}
