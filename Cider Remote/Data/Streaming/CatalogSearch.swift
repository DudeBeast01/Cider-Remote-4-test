import Foundation

/// A song from Apple's public iTunes Search API
struct CatalogSong: Decodable, Identifiable {
    let trackId: Int
    let trackName: String
    let artistName: String?
    let artworkUrl100: URL?
    let isStreamable: Bool?

    var id: Int { trackId }
}

/// Searches the catalogue without a developer token. MusicKit's own search needs a paid developer account.
enum CatalogSearch {
    private struct Response: Decodable {
        let results: [CatalogSong]
    }

    static func songs(matching term: String) async throws -> [CatalogSong] {
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "country", value: Locale.current.region?.identifier ?? "US"),
            URLQueryItem(name: "limit", value: "50")
        ]

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        return try JSONDecoder().decode(Response.self, from: data).results
            .filter { $0.isStreamable != false }
    }
}
