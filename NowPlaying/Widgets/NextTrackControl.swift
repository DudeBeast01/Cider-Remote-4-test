// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents

/// A one-tap "Next track" control for Control Center.
@available(iOS 18.0, *)
struct NextTrackControl: ControlWidget {
    static let kind: String = "com.dudebeast01.squirkleconnect.NextTrackControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, provider: Self.Provider()) { device in
            ControlWidgetButton("Next track", action: TimeTrackIntent(device: device, timeAction: .skip)) { _ in
                Label("Next", systemImage: "forward.fill")
            }
            .tint(Color.cider)
            .disabled(!device.isActive)
        }
        .displayName("Next track")
        .description("Skip to the next track on a Cider device")
        .promptsForUserConfiguration()
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: PlayPauseControl.PlayPauseConfiguration) -> DeviceEntity {
            configuration.device ?? .placeholder
        }

        func currentValue(configuration: PlayPauseControl.PlayPauseConfiguration) async throws -> DeviceEntity {
            guard var device = configuration.device else { return .placeholder }
            let (status, _) = await device.sendRequest(endpoint: device.useV2 ? "playback/state" : "playback/active")
            device.isActive = status == 200
            return device
        }
    }
}
