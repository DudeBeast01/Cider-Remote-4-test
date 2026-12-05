// Made by Lumaa

import ActivityKit
import WidgetKit
import SwiftUI
import AppIntents

struct NowPlayingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NowPlayingAttributes.self) { context in
            lockScreen(context)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(Color.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    artwork(context, side: 52)
                }

                DynamicIslandExpandedRegion(.center) {
                    titles(context)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        progress(context)
                        controls(context)
                    }
                }
            } compactLeading: {
                artwork(context, side: 24)
            } compactTrailing: {
                Image(systemName: context.state.trackInfo.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(Color.cider)
            } minimal: {
                artwork(context, side: 22)
            }
            .keylineTint(Color.cider)
        }
    }

    private func lockScreen(_ context: ActivityViewContext<NowPlayingAttributes>) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                artwork(context, side: 52)
                titles(context)
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
            }
            progress(context)
            controls(context)
        }
        .padding(14)
    }

    private func titles(_ context: ActivityViewContext<NowPlayingAttributes>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(context.state.trackInfo.title)
                .font(.headline)
                .foregroundStyle(Color.white)
                .lineLimit(1)
            Text(context.state.trackInfo.artist)
                .font(.subheadline)
                .foregroundStyle(Color.gray)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func progress(_ context: ActivityViewContext<NowPlayingAttributes>) -> some View {
        let track = context.state.trackInfo

        if track.duration > 0 {
            let position = min(max(track.position, 0), track.duration)
            // While playing, iOS advances the bar itself from these dates
            let start = track.updatedAt.addingTimeInterval(-position)
            let end = start.addingTimeInterval(track.duration)

            Group {
                if track.isPlaying {
                    ProgressView(timerInterval: start...end, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: position, total: track.duration)
                }
            }
            .progressViewStyle(.linear)
            .tint(Color.white)
        }
    }

    private func controls(_ context: ActivityViewContext<NowPlayingAttributes>) -> some View {
        HStack(spacing: 48) {
            control("previous", "backward.fill", context)
            control("playpause", context.state.trackInfo.isPlaying ? "pause.fill" : "play.fill", context)
            control("next", "forward.fill", context)
        }
    }

    private func control(_ command: String, _ symbol: String, _ context: ActivityViewContext<NowPlayingAttributes>) -> some View {
        Button(intent: LiveControlIntent(command: command, deviceID: context.attributes.device.id.uuidString)) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.white)
                .frame(width: 44, height: 30)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func artwork(_ context: ActivityViewContext<NowPlayingAttributes>, side: CGFloat) -> some View {
        Group {
            if let data = context.state.trackInfo.thumbnail, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
            } else {
                Image(systemName: "music.note")
                    .resizable()
                    .scaledToFit()
                    .padding(side * 0.2)
            }
        }
        .scaledToFill()
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side / 8))
    }

    struct NowPlayingAttributes: ActivityAttributes {
        let device: Device

        public struct ContentState: Codable, Hashable {
            public func hash(into hasher: inout Hasher) {
                hasher.combine(trackInfo.id)
            }

            var trackInfo: LiveActivityManager.DisplayingTrack
        }
    }
}
