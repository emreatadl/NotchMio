import AppKit
import NotchMioCore
import SwiftUI

/// The borderless, transparent panel that sits over the notch on every Space, including full-screen apps.
final class NotchPanel: NSPanel {
    convenience init() {
        self.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    }

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing backingStoreType: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backingStoreType, defer: flag)
        isFloatingPanel = true
        // Above the menu bar so the shape can cover the notch area.
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        // Clicks pass through to the menu bar until the notch is opened.
        ignoresMouseEvents = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Borderless windows must be allowed to overlap the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Lets the first click on a button act immediately, without first focusing the panel.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// Size of the camera housing, from the areas macOS reports on either side of it.
    var notchMetrics: NotchMetrics { metrics(for: .small) }

    func metrics(for size: NotchMetrics.CapsuleSize) -> NotchMetrics {
        if safeAreaInsets.top > 0,
           let left = auxiliaryTopLeftArea?.width,
           let right = auxiliaryTopRightArea?.width {
            let width = frame.width - left - right
            if width > 0 {
                return NotchMetrics(notchSize: CGSize(width: width, height: safeAreaInsets.top), hasPhysicalNotch: true)
            }
        }
        return .virtual(menuBarHeight: frame.maxY - visibleFrame.maxY, size: size)
    }
}
