// Made by Lumaa

import SwiftUI

enum BrowserTab: String, CaseIterable, Identifiable {
    case albums
    case playlists
    case songs
    case artists

    var id: String {
        self.rawValue
    }

    var localized: String {
        switch self {
            case .albums:
                "Albums"
            case .playlists:
                "Playlists"
            case .songs:
                "Songs"
            case .artists:
                "Artists"
        }
    }

    var symbol: String {
        switch self {
            case .albums:
                "square.stack"
            case .playlists:
                "music.note.list"
            case .songs:
                "music.note"
            case .artists:
                "music.mic"
        }
    }

    @ViewBuilder
    var view: some View {
        Label(self.localized, systemImage: self.symbol)
            .lineLimit(1)
            .multilineTextAlignment(.leading)
    }
}
