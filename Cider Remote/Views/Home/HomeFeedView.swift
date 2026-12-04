import SwiftUI

/// Rows of Apple Music content which play on the given Cider device
struct HomeFeedView: View {
    @ObservedObject var device: Device
    /// Bump this to reload the rows, e.g. from pull to refresh
    var reloadToken: Int = 0
    /// Called once Cider has accepted the item
    let didPlay: () -> Void

    @State private var shelves: [HomeShelf] = []
    @State private var isLoading: Bool = false
    @State private var playFailed: Bool = false

    /// Reloads when the device comes online or the token changes
    private var loadKey: String {
        "\(device.isActive)-\(reloadToken)"
    }

    var body: some View {
        Section {
            status
                .task(id: loadKey) {
                    await load()
                }
                .alert("Couldn't Play", isPresented: $playFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Cider on \(device.friendlyName) didn't accept that item.")
                }
        } header: {
            Text("Listen on \(device.friendlyName)")
        }

        ForEach(shelves) { shelf in
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(shelf.items) { item in
                            tile(item)
                        }
                    }
                    .padding(.horizontal)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } header: {
                Text(shelf.title)
            }
            .disabled(!device.isActive)
        }
    }

    @ViewBuilder
    private var status: some View {
        if !device.isActive {
            Text("Open Cider on your computer to see your music.")
                .foregroundStyle(.secondary)
        } else if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
        } else if shelves.isEmpty {
            Button("Nothing loaded. Try again") {
                Task { await load() }
            }
        } else {
            Text("Tap anything below to play it in Cider.")
                .foregroundStyle(.secondary)
        }
    }

    private func tile(_ item: HomeItem) -> some View {
        Button {
            Task { await play(item) }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                AsyncImage(url: item.artworkURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.secondary.opacity(0.2)
                }
                .frame(width: 140, height: 140)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Text(item.title)
                    .font(.subheadline)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 140, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func load() async {
        guard device.isActive else { return }

        isLoading = shelves.isEmpty
        let loaded = await HomeFeed.load(from: device)
        // Keep what is on screen if this load was cancelled or came back empty
        if !Task.isCancelled && !loaded.isEmpty {
            shelves = loaded
        }
        isLoading = false
    }

    @MainActor
    private func play(_ item: HomeItem) async {
        do {
            let path = device.useV2 ? "playback/play-href" : "playback/play-item-href"
            _ = try await device.sendRequest(endpoint: path, method: "POST", body: ["href": item.href])
            didPlay()
        } catch {
            print("Error playing \(item.href): \(error)")
            playFailed = true
        }
    }
}
