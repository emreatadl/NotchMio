import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac (and its display) awake with an IOKit power assertion, like `caffeinate -d`.
@MainActor
final class CaffeinateService: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var endsAt: Date?

    var onChange: (@MainActor (Bool) -> Void)?

    private var assertionID = IOPMAssertionID(0)
    private var expiryTask: Task<Void, Never>?

    func toggle() {
        isActive ? deactivate() : activate()
    }

    /// Keeps the Mac awake, forever or for `duration` seconds.
    func activate(for duration: TimeInterval? = nil) {
        if !isActive {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "NotchMio keep awake" as CFString,
                &id
            )
            guard result == kIOReturnSuccess else { return }
            assertionID = id
            isActive = true
            onChange?(true)
        }
        expiryTask?.cancel()
        if let duration {
            endsAt = Date().addingTimeInterval(duration)
            expiryTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(duration))
                guard !Task.isCancelled else { return }
                self?.deactivate()
            }
        } else {
            endsAt = nil
        }
    }

    func deactivate(notify: Bool = true) {
        expiryTask?.cancel()
        expiryTask = nil
        endsAt = nil
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isActive = false
        if notify { onChange?(false) }
    }
}
