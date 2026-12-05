// Made by Lumaa

import Foundation
import AppIntents

/// Plays an Apple Music href (album/playlist/song) on a device. This is what the
/// Recently Played and Favorites widget tiles use.
struct PlayHrefIntent: AppIntent {
    static var title: LocalizedStringResource = "Play something on Cider"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Start an album, playlist or song on a paired Cider device")

    @Parameter(title: "Device", requestDisambiguationDialog: IntentDialog(stringLiteral: "What Cider device do you want to use?"))
    var device: DeviceEntity

    @Parameter(title: "Item")
    var href: String

    static var parameterSummary: some ParameterSummary {
        Summary("Play \(\.$href) on \(\.$device)")
    }

    init() {}

    init(device: DeviceEntity, href: String) {
        self.device = device
        self.href = href
    }

    func perform() async throws -> some IntentResult {
        let path = device.useV2 ? "playback/play-href" : "playback/play-item-href"
        _ = await device.sendRequest(endpoint: path, method: "POST", body: ["href": href])
        try? await Task.sleep(for: .milliseconds(600))
        await LiveControlIntent.refreshSnapshot(from: device)
        return .result()
    }
}