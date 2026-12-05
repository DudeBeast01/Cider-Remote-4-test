// Made by Lumaa

import Foundation
import AppIntents

struct RemoteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        return [
            AppShortcut(
                intent: TogglePlayIntent(),
                phrases: [
                    "Pause on \(.applicationName)",
                    "Play on \(.applicationName)",
                    "Stop \(.applicationName)"
                ],
                shortTitle: "Play/Pause Squirkle Connect",
                systemImageName: "playpause.fill"
            ),
            AppShortcut(
                intent: SleepTimerIntent(),
                phrases: [
                    "Set a sleep timer on \(.applicationName)",
                    "Sleep timer on \(.applicationName)"
                ],
                shortTitle: "Sleep Timer",
                systemImageName: "timer"
            ),
            AppShortcut(
                intent: SwitchDeviceIntent(),
                phrases: [
                    "Switch device on \(.applicationName)",
                    "Play on another Cider with \(.applicationName)"
                ],
                shortTitle: "Switch Device",
                systemImageName: "desktopcomputer"
            ),
            AppShortcut(
                intent: OpenPlayerIntent(),
                phrases: [
                    "Open \(.applicationName)",
                    "Show what's playing on \(.applicationName)"
                ],
                shortTitle: "Open Player",
                systemImageName: "play.circle"
            )
        ]
    }
}
