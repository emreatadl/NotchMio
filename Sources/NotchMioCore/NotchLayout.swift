import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// What the notch is showing. The order of precedence is decided by `NotchPresentation.resolve`.
public enum NotchPresentation: Equatable, Sendable {
    case idle
    case compact(CompactKind)
    case hud(HUDKind)
    case expanded

    public enum CompactKind: Equatable, Sendable { case music, timer }
    public enum HUDKind: Equatable, Sendable { case volume, brightness, battery, message }

    /// Expanded beats a transient HUD, which beats a live activity (music before timer), which beats idle.
    public static func resolve(
        isExpanded: Bool,
        hud: HUDKind?,
        musicPlaying: Bool,
        timerActive: Bool
    ) -> NotchPresentation {
        if isExpanded { return .expanded }
        if let hud { return .hud(hud) }
        if musicPlaying { return .compact(.music) }
        if timerActive { return .compact(.timer) }
        return .idle
    }
}

/// Sizes of every notch state, derived from the physical notch of the screen.
public struct NotchMetrics: Equatable, Sendable {
    public enum CapsuleSize: String, CaseIterable, Sendable {
        case small, medium, large

        public var dimensions: CGSize {
            switch self {
            case .small: return CGSize(width: 86, height: 20)
            case .medium: return CGSize(width: 100, height: 23)
            case .large: return CGSize(width: 112, height: 26)
            }
        }
    }

    public private(set) var topInset: CGFloat = 0

    /// Size of the hardware notch (or of the virtual one on screens without a notch).
    public var notchSize: CGSize
    /// False on external displays and Macs without a notch where a floating capsule is used.
    public var hasPhysicalNotch: Bool

    public init(notchSize: CGSize, hasPhysicalNotch: Bool) {
        self.notchSize = notchSize
        self.hasPhysicalNotch = hasPhysicalNotch
    }

    /// Default used when the screen does not report a notch.
    public static func virtual(menuBarHeight: CGFloat, size: CapsuleSize = .small) -> NotchMetrics {
        var metrics = NotchMetrics(notchSize: size.dimensions, hasPhysicalNotch: false)
        let bar = menuBarHeight > 0 ? menuBarHeight : 24
        metrics.topInset = max(1, floor((bar - metrics.notchSize.height) / 2))
        return metrics
    }

    /// Width added on each side of the notch for a live activity.
    public var compactWing: CGFloat { notchSize.height + 14 }
    /// Width added on each side of the notch for a HUD.
    public var hudWing: CGFloat { 92 }

    /// Extra height of a message HUD.
    public var messageHeight: CGFloat { 40 }

    public var headerHeight: CGFloat { hasPhysicalNotch ? notchSize.height : max(28, notchSize.height) }

    public var expandedSize: CGSize {
        CGSize(width: max(notchSize.width + 400, 620), height: headerHeight + 168)
    }

    public func size(for presentation: NotchPresentation) -> CGSize {
        switch presentation {
        case .idle:
            return notchSize
        case .compact:
            return CGSize(width: notchSize.width + compactWing * 2, height: notchSize.height)
        case .hud(.message):
            // Messages need a line of text under the notch.
            return CGSize(width: notchSize.width + hudWing * 2, height: notchSize.height + messageHeight)
        case .hud:
            return CGSize(width: notchSize.width + hudWing * 2, height: notchSize.height)
        case .expanded:
            return expandedSize
        }
    }

    /// The area that opens the notch on hover.
    public func hoverSize(for presentation: NotchPresentation) -> CGSize {
        let size = size(for: presentation)
        return CGSize(width: size.width, height: max(size.height + topInset, hasPhysicalNotch ? notchSize.height : 24))
    }

    /// Room the host window needs so every state, plus its shadow, fits without resizing the window.
    public var windowSize: CGSize {
        CGSize(width: expandedSize.width + 80, height: expandedSize.height + 40)
    }
}
