import SwiftUI
import MediaPlayer

/// Search and play Apple Music on this device, without a Cider connection
struct PhoneStreamingView: View {
    @Environment(\.openURL) private var openURL: OpenURLAction
    @Environment(\.scenePhase) private var scenePhase: ScenePhase

    @StateObject private var player = PhonePlayer()
    @ObservedObject private var music = CurrentMusicService.shared

    @State private var query: String = ""
    @State private var results: [CatalogSong] = []
    @State private var playlists: [MPMediaPlaylist] = []
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var isSearching: Bool = false
    @State private var searchMessage: String? = nil

    private var showingError: Binding<Bool> {
        Binding(
            get: { player.errorMessage != nil },
            set: { if !$0 { player.errorMessage = nil } }
        )
    }

    var body: some View {
        Group {
            if music.hasMediaAccess {
                library
            } else {
                ContentUnavailableView {
                    Label("Apple Music Access Needed", systemImage: "music.note")
                } description: {
                    Text("Sign in to your Apple Account on this device, then allow access to Media & Apple Music.")
                } actions: {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                }
            }
        }
        .navigationTitle("Stream")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: music.hasMediaAccess) {
            guard music.hasMediaAccess else { return }

            music.updateCurrentTrack()
            loadPlaylists()
        }
        .onChange(of: scenePhase) { _, newValue in
            if newValue == .active {
                music.updateCurrentTrack()
            }
        }
        .alert("Couldn't Play", isPresented: showingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(player.errorMessage ?? "")
        }
    }

    private var library: some View {
        List {
            if isSearching {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let searchMessage {
                Text(searchMessage)
                    .foregroundStyle(.secondary)
            }

            if !results.isEmpty {
                Section("Songs") {
                    ForEach(results) { song in
                        Button {
                            player.play(song, in: results)
                        } label: {
                            songRow(song)
                        }
                        .tint(Color.primary)
                    }
                }
            } else if query.isEmpty {
                Section("Your playlists") {
                    if playlists.isEmpty {
                        Text("No playlists found. Search above to play a song.")
                            .foregroundStyle(.secondary)
                    }

                    ForEach(playlists, id: \.persistentID) { playlist in
                        Button {
                            player.play(playlist)
                        } label: {
                            Label(playlist.name ?? "Untitled Playlist", systemImage: "music.note.list")
                        }
                        .tint(Color.primary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        // Kept at the top so it never collides with the now-playing bar
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search Apple Music")
        // Search on submit only: Apple limits this API to about 20 calls a minute
        .onSubmit(of: .search) {
            search()
        }
        .onChange(of: query) { _, _ in
            clearSearch()
        }
        .safeAreaInset(edge: .bottom) {
            if let track = music.currentTrack {
                nowPlaying(track)
            }
        }
    }

    private func songRow(_ song: CatalogSong) -> some View {
        HStack(spacing: 12) {
            AsyncImage(url: song.artworkUrl100) { image in
                image.resizable()
            } placeholder: {
                Color.secondary.opacity(0.2)
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading) {
                Text(song.trackName)
                    .lineLimit(1)
                Text(song.artistName ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private func nowPlaying(_ track: CurrentTrack) -> some View {
        HStack(spacing: 12) {
            if let data = track.artworkData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            VStack(alignment: .leading) {
                Text(track.title)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button("Previous", systemImage: "backward.fill") {
                player.previous()
            }

            Button(music.isPlaying ? "Pause" : "Play", systemImage: music.isPlaying ? "pause.fill" : "play.fill") {
                player.togglePlayPause()
            }
            .font(.title2)
            .frame(width: 32)

            Button("Next", systemImage: "forward.fill") {
                player.next()
            }
        }
        .labelStyle(.iconOnly)
        .tint(Color.cider)
        .padding()
        .background(.bar)
    }

    private func loadPlaylists() {
        let collections = MPMediaQuery.playlists().collections ?? []
        playlists = collections
            .compactMap { $0 as? MPMediaPlaylist }
            .filter { $0.count > 0 }
    }

    private func clearSearch() {
        searchTask?.cancel()
        results = []
        isSearching = false
        searchMessage = nil
    }

    private func search() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        clearSearch()
        guard !term.isEmpty else { return }

        isSearching = true
        searchTask = Task { @MainActor in
            do {
                let found = try await CatalogSearch.songs(matching: term)
                guard !Task.isCancelled else { return }

                results = found
                searchMessage = found.isEmpty ? "No songs found." : nil
            } catch {
                guard !Task.isCancelled else { return }

                searchMessage = "Search failed. Check your connection and try again."
            }

            isSearching = false
        }
    }
}
