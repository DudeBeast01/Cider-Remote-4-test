// Made by Lumaa

import Foundation
import AppIntents

/// A duration picker for the sleep timer, shared by the intent and the control.
enum SleepDuration: String, AppEnum {
    case off = "0"
    case fifteen = "15"
    case thirty = "30"
    case fortyFive = "45"
    case sixty = "60"

    var minutes: Int { Int(rawValue) ?? 0 }

    static var caseDisplayRepresentations: [SleepDuration : DisplayRepresentation] {
        [
            .off: DisplayRepresentation(stringLiteral: "Off"),
            .fifteen: DisplayRepresentation(stringLiteral: "15 minutes"),
            .thirty: DisplayRepresentation(stringLiteral: "30 minutes"),
            .fortyFive: DisplayRepresentation(stringLiteral: "45 minutes"),
            .sixty: DisplayRepresentation(stringLiteral: "60 minutes")
        ]
    }

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Duration"

    var systemImage: String {
        switch self {
            case .off: "timer"
            case .fifteen, .thirty, .fortyFive, .sixty: "timer.circle.fill"
        }
    }
}

/// Arms (or clears) the sleep timer for a device. The deadline is stored in the
/// shared snapshot so the widget can show it, and the app enforces it while open.
struct SleepTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Set a sleep timer on Cider"
    static var description: IntentDescription = IntentDescription(stringLiteral: "Pause Cider playback after the chosen number of minutes")

    @Parameter(title: "Device", requestDisambiguationDialog: IntentDialog(stringLiteral: "What Cider device do you want to use?"))
    var device: DeviceEntity

    @Parameter(title: "Duration", default: .thirty)
    var duration: SleepDuration

    static var parameterSummary: some ParameterSummary {
        Summary("Sleep for \(\.$duration) on \(\.$device)")
    }

    init() {}

    init(device: DeviceEntity, duration: SleepDuration) {
        self.device = device
        self.duration = duration
    }

    func perform() async throws -> some IntentResult {
        var snapshot = SnapshotStore.current
        snapshot.deviceID = device.id
        snapshot.deviceName = device.name
        snapshot.sleepTimerEnd = duration.minutes > 0
            ? Date().addingTimeInterval(TimeInterval(duration.minutes * 60))
            : nil
        SnapshotStore.write(snapshot, force: true)
        return .result()
    }
}