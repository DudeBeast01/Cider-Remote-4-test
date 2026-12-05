// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents

/// Sleep timer control. The deadline lives in the shared snapshot so the app and
/// the widgets agree on when playback should stop.
@available(iOS 18.0, *)
struct SleepTimerControl: ControlWidget {
    static let kind: String = "com.dudebeast01.squirkleconnect.SleepTimerControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, intent: Self.SleepTimerConfiguration.self) { config in
            let device = config.device ?? .placeholder
            let duration = config.duration ?? .thirty

            ControlWidgetButton(
                duration == .off ? "Sleep Timer Off" : "Sleep \(duration.minutes) min",
                action: SleepTimerIntent(device: device, duration: duration)
            ) { _ in
                Label {
                    Text(duration == .off ? "Off" : "\(duration.minutes)m")
                } icon: {
                    Image(systemName: duration.systemImage)
                }
            }
            .tint(Color.cider)
        }
        .displayName("Sleep timer")
        .description("Pause a Cider device after a set number of minutes")
        .promptsForUserConfiguration()
    }

    struct SleepTimerConfiguration: ControlConfigurationIntent {
        static var title: LocalizedStringResource = "Select a Device & a duration"
        static var description: IntentDescription? = IntentDescription(stringLiteral: "Select the Cider instance and how long to keep playing.")

        @Parameter(title: "Device")
        var device: DeviceEntity?

        @Parameter(title: "Duration")
        var duration: SleepDuration?

        init(device: DeviceEntity, duration: SleepDuration = .thirty) {
            self.device = device
            self.duration = duration
        }

        init() {}
    }
}
