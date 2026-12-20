import NotchMioCore
import SwiftUI

/// Volume, brightness, battery and message HUDs, drawn around the notch.
struct HUDView: View {
    let metrics: NotchMetrics
    @EnvironmentObject private var transient: TransientCenter

    var body: some View {
        if let activity = transient.current {
            switch activity.kind {
            case .volume(let level, let muted):
                wings(
                    left: Image(systemName: volumeSymbol(level: level, muted: muted)).contentTransition(.symbolEffect(.replace)),
                    right: LevelBar(value: muted ? 0 : level, tint: .white)
                )
            case .brightness(let level):
                wings(
                    left: Image(systemName: level < 0.5 ? "sun.min.fill" : "sun.max.fill").foregroundStyle(.yellow),
                    right: LevelBar(value: level, tint: .yellow)
                )
            case .battery(let level, let charging):
                wings(
                    left: Image(systemName: charging ? "bolt.fill" : "battery.100").foregroundStyle(.green),
                    right: Text("\(level)%").font(.system(size: 13, weight: .semibold).monospacedDigit()).foregroundStyle(.green)
                )
            case .message(let symbol, let title, let detail):
                VStack(spacing: 0) {
                    wings(
                        left: Image(systemName: symbol).foregroundStyle(.orange),
                        right: Text(detail ?? "").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                    )
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 18)
                        .frame(height: metrics.messageHeight - 8)
                }
            }
        }
    }

    private func wings(left: some View, right: some View) -> some View {
        HStack(spacing: 0) {
            left
                .font(.system(size: 14, weight: .semibold))
                .frame(width: metrics.hudWing)
            Spacer(minLength: metrics.notchSize.width)
            right
                .padding(.trailing, 14)
                .frame(width: metrics.hudWing)
        }
        .frame(height: metrics.notchSize.height)
    }

    private func volumeSymbol(level: Double, muted: Bool) -> String {
        if muted || level == 0 { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        if level < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
}

struct LevelBar: View {
    let value: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule()
                    .fill(tint)
                    .frame(width: max(4, proxy.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 5)
        .animation(.spring(response: 0.25, dampingFraction: 0.9), value: value)
    }
}
