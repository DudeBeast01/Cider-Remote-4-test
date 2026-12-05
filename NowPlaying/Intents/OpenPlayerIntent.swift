// Made by Lumaa

import Foundation
import AppIntents

/// Opens Squirkle Connect's player. Widget taps use this so the user lands on
/// the now-playing screen instead of wherever they left off.
struct OpenPlayerIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Squirkle Connect"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Open the Squirkle Connect player")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Device")
    var device: DeviceEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Open Squirkle Connect")
    }

    init() {}

    init(device: DeviceEntity?) {
        self.device = device
    }

    func perform() async throws -> some IntentResult {
        var resolved = self.device
        if resolved == nil {
            resolved = await DeviceQuery().defaultResult()
        }
        if let resolved {
            UserDefaults.main.set(resolved.id.uuidString, forKey: "homeDeviceID")
        }
        return .result()
    }
}