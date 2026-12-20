import NotchMioCore
import SwiftUI

/// Album art on the left of the notch, a visualizer on the right.
struct CompactMusicView: View {
    let metrics: NotchMetrics
    @EnvironmentObject private var nowPlaying: NowPlayingService

    var body: some View {
        let height = metrics.notchSize.height
        HStack(spacing: 0) {
            ArtworkView(image: nowPlaying.artwork, cornerRadius: 6)
                .frame(width: height - (metrics.hasPhysicalNotch ? 10 : 6), height: height - (metrics.hasPhysicalNotch ? 10 : 6))
                .frame(width: metrics.compactWing)
            if metrics.hasPhysicalNotch {
                Spacer(minLength: metrics.notchSize.width)
            } else {
                Text(nowPlaying.info?.title ?? "NotchMio")
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .frame(width: metrics.notchSize.width)
            }
            MusicVisualizer(isPlaying: nowPlaying.isPlaying, color: Color(nsColor: nowPlaying.accentColor))
                .frame(width: 18, height: height * 0.42)
                .frame(width: metrics.compactWing)
        }
        .frame(height: height)
    }
}

/// Timer icon on the left, remaining time on the right.
struct CompactTimerView: View {
    let metrics: NotchMetrics
    @EnvironmentObject private var timer: TimerService

    var body: some View {
        let height = metrics.notchSize.height
        HStack(spacing: 0) {
            Image(systemName: "timer")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.orange)
                .frame(width: metrics.compactWing)
            Spacer(minLength: metrics.notchSize.width)
            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                Text(DurationFormatter.countdown(timer.countdown.remaining(at: context.date)))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.orange)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(width: metrics.compactWing)
        }
        .frame(height: height)
    }
}

struct ArtworkView: View {
    let image: NSImage?
    var cornerRadius: CGFloat = 8

    var body: some View {
        // Keep the proposed bounds independent of a wide or portrait source image.
        Color.clear.overlay {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [.gray.opacity(0.5), .gray.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "music.note")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// Four bars that dance while music plays. Decorative: it does not analyse the audio.
struct MusicVisualizer: View {
    let isPlaying: Bool
    let color: Color

    private let speeds: [Double] = [7.1, 9.3, 6.2, 8.4]
    private let phases: [Double] = [0, 1.7, 3.1, 4.4]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isPlaying)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            GeometryReader { proxy in
                HStack(alignment: .center, spacing: 2) {
                    ForEach(0..<4, id: \.self) { index in
                        let wave = (sin(time * speeds[index] + phases[index]) + sin(time * speeds[index] * 0.53)) / 4 + 0.5
                        Capsule()
                            .fill(color)
                            .frame(height: proxy.size.height * (isPlaying ? 0.25 + 0.75 * wave : 0.2))
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: isPlaying)
    }
}
