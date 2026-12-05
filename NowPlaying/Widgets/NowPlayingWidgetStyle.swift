// Made by Lumaa

import SwiftUI
import WidgetKit
import AppIntents
import UIKit

/// Shared look for the now-playing widgets.
enum NowPlayingWidgetStyle {
    static func artwork(_ snapshot: NowPlayingSnapshot, side: CGFloat) -> some View {
        Group {
            if let data = snapshot.artworkData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.cider)
                    .padding(side * 0.22)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side / 8, style: .continuous))
    }

    static func titles(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(snapshot.title)
                .font(.headline)
                .lineLimit(1)
            Text(snapshot.artist)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    static func progress(_ snapshot: NowPlayingSnapshot) -> some View {
        if snapshot.duration > 0 {
            let position = min(max(snapshot.position, 0), snapshot.duration)
            ProgressView(value: position, total: snapshot.duration)
                .tint(Color.cider)
        }
    }

    static func controls(_ device: DeviceEntity, _ snapshot: NowPlayingSnapshot) -> some View {
        HStack(spacing: 28) {
            Button(intent: TimeTrackIntent(device: device, timeAction: .back)) {
                Image(systemName: "backward.fill")
            }
            .buttonStyle(.plain)
            .disabled(!device.isActive)

            Button(intent: WidgetPlayPauseIntent(deviceID: device.id.uuidString)) {
                Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
            }
            .buttonStyle(.plain)
            .disabled(!device.isActive)

            Button(intent: TimeTrackIntent(device: device, timeAction: .skip)) {
                Image(systemName: "forward.fill")
            }
            .buttonStyle(.plain)
            .disabled(!device.isActive)
        }
        .font(.title3)
        .foregroundStyle(Color.cider)
    }
}