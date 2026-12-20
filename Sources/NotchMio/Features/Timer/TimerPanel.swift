import NotchMioCore
import SwiftUI

struct TimerPanel: View {
    @EnvironmentObject private var timer: TimerService

    private let presets: [Double] = [1, 3, 5, 10, 15, 25, 45, 60]

    var body: some View {
        HStack(spacing: 26) {
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                let active = timer.isActive
                ZStack {
                    Circle().stroke(.white.opacity(0.12), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: active ? 1 - timer.countdown.progress(at: context.date) : 0)
                        .stroke(.orange, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(active ? DurationFormatter.countdown(timer.countdown.remaining(at: context.date)) : "--:--")
                        .font(.system(size: 21, weight: .semibold).monospacedDigit())
                        .foregroundStyle(active ? Color.white : Color.secondary)
                }
            }
            .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(52), spacing: 8), count: 4), spacing: 8) {
                    ForEach(presets, id: \.self) { minutes in
                        Button { timer.start(minutes: minutes) } label: {
                            Text(minutes >= 60 ? "\(Int(minutes / 60))h" : "\(Int(minutes))m")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 52, height: 26)
                                .background(Capsule().fill(.white.opacity(0.1)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if timer.isActive {
                    HStack(spacing: 18) {
                        ControlButton(symbol: timer.isRunning ? "pause.fill" : "play.fill", size: 15) { timer.togglePause() }
                        ControlButton(symbol: "goforward.60", size: 15) { timer.add(minutes: 1) }
                        ControlButton(symbol: "xmark", size: 14) { timer.cancel() }
                    }
                } else {
                    Text("Pick a duration to start.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
