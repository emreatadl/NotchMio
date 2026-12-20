import Foundation
import NotchMioCore

/// The notch countdown timer. The state lives in `Countdown`; this class schedules the finish.
@MainActor
final class TimerService: ObservableObject {
    @Published private(set) var countdown = Countdown()
    var onFinish: (@MainActor () -> Void)?

    var isActive: Bool { countdown.isActive }
    var isRunning: Bool { if case .running = countdown.phase { return true } else { return false } }

    private var finishTask: Task<Void, Never>?

    func start(minutes: Double) {
        countdown.start(duration: minutes * 60)
        scheduleFinish()
    }

    func togglePause() {
        if isRunning { countdown.pause() } else { countdown.resume() }
        scheduleFinish()
    }

    func add(minutes: Double) {
        countdown.add(minutes * 60)
        scheduleFinish()
    }

    func cancel() {
        countdown.cancel()
        scheduleFinish()
    }

    private func scheduleFinish() {
        finishTask?.cancel()
        guard isRunning else { return }
        let remaining = countdown.remaining()
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled, let self else { return }
            if self.countdown.isFinished() {
                self.countdown.cancel()
                self.onFinish?()
            } else {
                self.scheduleFinish()
            }
        }
    }
}
