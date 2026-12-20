import Foundation

/// Decides whether a sampled level (such as display brightness) jumped enough between two
/// consecutive samples to be a user action rather than slow drift like auto-brightness.
public struct LevelChangeDetector: Sendable {
    public var minimumStep: Double
    public private(set) var lastValue: Double?

    public init(minimumStep: Double) {
        self.minimumStep = minimumStep
    }

    /// Records `value` and returns true when it differs from the previous sample by at least
    /// `minimumStep`. The first sample only primes the detector. Because every sample becomes the
    /// new baseline, slow drift never adds up to a false report.
    public mutating func accept(_ value: Double) -> Bool {
        defer { lastValue = value }
        guard let last = lastValue else { return false }
        return abs(value - last) >= minimumStep
    }
}
