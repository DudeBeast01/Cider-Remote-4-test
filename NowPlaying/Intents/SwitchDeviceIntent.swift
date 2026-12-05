// Made by Lumaa

import Foundation
import AppIntents

/// Makes the given device the one Home and the widgets play on.
struct SwitchDeviceIntent: AppIntent {
    static var title: LocalizedStringResource = "Play on a Cider device"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Choose which paired Cider device Home and the widgets use")

    @Parameter(title: "Device", requestDisambiguationDialog: IntentDialog(stringLiteral: "What Cider device do you want to use?"))
    var device: DeviceEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Play on \(\.$device)")
    }

    init() {}

    init(device: DeviceEntity) {
        self.device = device
    }

    func perform() async throws -> some IntentResult {
        UserDefaults.main.set(device.id.uuidString, forKey: "homeDeviceID")
        return .result()
    }
}