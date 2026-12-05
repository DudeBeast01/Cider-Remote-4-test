// Made by Lumaa

import Foundation

struct LibraryArtist: Identifiable, Hashable {
    let id: String
    let name: String
    let artwork: String

    init(data: [String: Any]) {
        let attributes: [String: Any] = data["attributes"] as? [String: Any] ?? [:]

        self.id = data["id"] as? String ?? UUID().uuidString
        self.name = attributes["name"] as? String ?? "Unknown Artist"

        if let artwork: [String: Any] = attributes["artwork"] as? [String: Any],
           let url = artwork["url"] as? String {
            let w = artwork["width"] as? Int ?? 500
            self.artwork = url.replacing(/\{(w|h)\}/, with: "\(w)")
        } else {
            self.artwork = "[NONE]"
        }
    }
}
