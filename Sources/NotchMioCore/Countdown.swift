import Foundation

/// Pure state machine behind the notch timer. Time is passed in, so it is deterministic to test.
public struct Countdown: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case running(endsAt: Date)
        case paused(remaining: TimeInterval)
    }

    public private(set) var phase: Phase = .idle
    public private(set) var total: TimeInterval = 0

    public init() {}

    public var isActive: Bool { phase != .idle }

    public mutating func start(duration: TimeInterval, now: Date = Date()) {
        guard duration > 0 else { return }
        total = duration
        phase = .running(endsAt: now.addingTimeInterval(duration))
    }

    public mutating func pause(now: Date = Date()) {
        guard case .running(let endsAt) = phase else { return }
        phase = .paused(remaining: max(0, endsAt.timeIntervalSince(now)))
    }

    public mutating func resume(now: Date = Date()) {
        guard case .paused(let remaining) = phase else { return }
        phase = .running(endsAt: now.addingTimeInterval(remaining))
    }

    public mutating func add(_ seconds: TimeInterval, now: Date = Date()) {
        switch phase {
        case .idle: start(duration: seconds, now: now)
        case .running(let endsAt):
            total += seconds
            phase = .running(endsAt: endsAt.addingTimeInterval(seconds))
        case .paused(let remaining):
            total += seconds
            phase = .paused(remaining: remaining + seconds)
        }
    }

    public mutating func cancel() {
        phase = .idle
        total = 0
    }

    public func remaining(at now: Date = Date()) -> TimeInterval {
        switch phase {
        case .idle: return 0
        case .running(let endsAt): return max(0, endsAt.timeIntervalSince(now))
        case .paused(let remaining): return remaining
        }
    }

    /// Fraction of the timer that has elapsed, 0...1.
    public func progress(at now: Date = Date()) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, 1 - remaining(at: now) / total))
    }

    public func isFinished(at now: Date = Date()) -> Bool {
        if case .running = phase { return remaining(at: now) <= 0 }
        return false
    }
}
