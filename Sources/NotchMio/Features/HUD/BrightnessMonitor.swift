import CoreGraphics
import Foundation
import NotchMioCore

/// Samples the built-in display's brightness through the private DisplayServices framework.
///
/// There is no public notification for brightness changes, so the value is sampled five times a second
/// (one cheap call). `LevelChangeDetector` only reports jumps between consecutive samples, which keeps
/// slow auto-brightness adjustments from popping up a HUD.
@MainActor
final class BrightnessMonitor {
    var onChange: (@MainActor (Double) -> Void)?

    fileprivate typealias GetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32

    private let queue = DispatchQueue(label: "dev.notchmio.brightness", qos: .utility)
    private var timer: DispatchSourceTimer?

    func start() {
        guard timer == nil, let getBrightness = Self.loadGetBrightness(), let display = Self.builtInDisplay() else { return }
        let sampler = BrightnessSampler(read: getBrightness, display: display) { [weak self] level in
            onMain { self?.onChange?(level) }
        }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(200), leeway: .milliseconds(50))
        timer.setEventHandler { sampler.sample() }
        timer.resume()
        self.timer = timer
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    private static func loadGetBrightness() -> GetBrightness? {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let handle = dlopen(path, RTLD_LAZY), let symbol = dlsym(handle, "DisplayServicesGetBrightness") else {
            return nil
        }
        return unsafeBitCast(symbol, to: GetBrightness.self)
    }

    private static func builtInDisplay() -> CGDirectDisplayID? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return nil }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return nil }
        return displays.first { CGDisplayIsBuiltin($0) != 0 }
    }
}

/// Runs on the monitor's background queue only.
private final class BrightnessSampler {
    private let read: BrightnessMonitor.GetBrightness
    private let display: CGDirectDisplayID
    private let report: (Double) -> Void
    private var detector = LevelChangeDetector(minimumStep: 0.03)

    init(read: BrightnessMonitor.GetBrightness, display: CGDirectDisplayID, report: @escaping (Double) -> Void) {
        self.read = read
        self.display = display
        self.report = report
    }

    func sample() {
        var value: Float = 0
        guard read(display, &value) == 0 else { return }
        let level = Double(value)
        if detector.accept(level) { report(level) }
    }
}
