import Foundation
import IOKit.ps

/// Follows the internal battery through IOKit power-source notifications (no polling).
@MainActor
final class BatteryMonitor: ObservableObject {
    enum Event {
        case pluggedIn(level: Int)
        case low(level: Int)
    }

    @Published private(set) var level: Int?
    @Published private(set) var isCharging = false
    @Published private(set) var isOnAC = false
    @Published private(set) var minutesToEmpty: Int?

    var hasBattery: Bool { level != nil }
    var onEvent: (@MainActor (Event) -> Void)?
    var lowThreshold: (@MainActor () -> Int)?

    private var source: CFRunLoopSource?
    private var warnedLow = false

    func start() {
        guard source == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let unmanaged = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.refresh(notify: true) }
        }, context) else { return }
        let source = unmanaged.takeRetainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.source = source
        refresh(notify: false)
    }

    private func refresh(notify: Bool) {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return }

        for powerSource in list {
            guard
                let description = IOPSGetPowerSourceDescription(info, powerSource)?.takeUnretainedValue() as? [String: Any],
                (description["Type"] as? String) == "InternalBattery"
            else { continue }

            let current = description["Current Capacity"] as? Int ?? 0
            let max = description["Max Capacity"] as? Int ?? 100
            let newLevel = max > 0 ? Int((Double(current) / Double(max) * 100).rounded()) : current
            let onAC = (description["Power Source State"] as? String) == "AC Power"
            let charging = description["Is Charging"] as? Bool ?? false
            let timeToEmpty = description["Time to Empty"] as? Int

            let wasOnAC = isOnAC
            level = newLevel
            isOnAC = onAC
            isCharging = charging
            minutesToEmpty = (timeToEmpty ?? -1) > 0 ? timeToEmpty : nil

            guard notify else { return }
            if onAC && !wasOnAC {
                onEvent?(.pluggedIn(level: newLevel))
            }
            let threshold = lowThreshold?() ?? 20
            if onAC || newLevel > threshold {
                warnedLow = false
            } else if !warnedLow {
                warnedLow = true
                onEvent?(.low(level: newLevel))
            }
            return
        }
    }
}
