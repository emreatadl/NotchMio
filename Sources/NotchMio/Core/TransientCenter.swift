import Foundation
import NotchMioCore

/// A short-lived message in the notch: a volume change, the charger being plugged in, a timer ending...
struct TransientActivity: Equatable {
    enum Kind: Equatable {
        case volume(level: Double, muted: Bool)
        case brightness(level: Double)
        case battery(level: Int, charging: Bool)
        case message(symbol: String, title: String, detail: String?)
    }

    var kind: Kind

    var hudKind: NotchPresentation.HUDKind {
        switch kind {
        case .volume: return .volume
        case .brightness: return .brightness
        case .battery: return .battery
        case .message: return .message
        }
    }
}

/// Shows one transient activity at a time. A new one replaces the current one and restarts its timer,
/// so holding the volume key keeps the HUD up.
@MainActor
final class TransientCenter: ObservableObject {
    @Published private(set) var current: TransientActivity?

    private var hideTask: Task<Void, Never>?

    func show(_ kind: TransientActivity.Kind, for duration: TimeInterval = 1.8) {
        current = TransientActivity(kind: kind)
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }

    func dismiss() {
        hideTask?.cancel()
        current = nil
    }
}
