import Combine
import MediaPlayer

/// Plays Apple Music on this device through the system Music player, so playback
/// continues in the background and "Send to Cider" can pick the track up.
final class PhonePlayer: ObservableObject {
    @Published var errorMessage: String? = nil

    private var player: MPMusicPlayerController { MPMusicPlayerController.systemMusicPlayer }

    /// Queues the given catalogue songs and starts at `song`
    func play(_ song: CatalogSong, in songs: [CatalogSong]) {
        let queue = MPMusicPlayerStoreQueueDescriptor(storeIDs: songs.map { String($0.trackId) })
        queue.startItemID = String(song.trackId)
        player.setQueue(with: queue)
        startQueue()
    }

    func play(_ playlist: MPMediaPlaylist) {
        player.setQueue(with: playlist)
        startQueue()
    }

    func togglePlayPause() {
        if player.playbackState == .playing {
            player.pause()
        } else {
            player.play()
        }
    }

    func next() {
        player.skipToNextItem()
    }

    func previous() {
        player.skipToPreviousItem()
    }

    private func startQueue() {
        player.prepareToPlay { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }

                if let error {
                    self.errorMessage = "\(error.localizedDescription)\n\nCheck that this device is signed in to an Apple Account with an active Apple Music subscription."
                } else {
                    self.player.play()
                }
            }
        }
    }
}
