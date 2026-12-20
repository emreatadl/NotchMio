import AppKit
import Combine
import NotchMioCore
import SwiftUI

/// Creates a notch on the right screens and routes mouse movement to them.
@MainActor
final class NotchController {
    private unowned let environment: AppEnvironment
    private var instances: [CGDirectDisplayID: NotchInstance] = [:]
    private var screenObserver: NSObjectProtocol?
    private var monitors: [Any] = []
    private var cancellables: Set<AnyCancellable> = []

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func start() {
        rebuild()

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            onMain { self?.rebuild() }
        }
        Publishers.CombineLatest3(environment.settings.$showOnAllScreens,
                                  environment.settings.$visibility,
                                  environment.settings.$capsuleSize)
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.rebuild() } }
            .store(in: &cancellables)

        // Mouse-moved monitors need no permission. The global one sees movement over other apps,
        // the local one sees movement over the panel itself once it accepts mouse events.
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            onMain { self?.mouseMoved() }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            onMain { self?.mouseMoved() }
            return event
        }) {
            monitors.append(local)
        }
    }

    private func mouseMoved() {
        let location = NSEvent.mouseLocation
        for instance in instances.values { instance.mouseMoved(to: location) }
    }

    private func targetScreens() -> [NSScreen] {
        if environment.settings.visibility == .menu { return [] }
        if environment.settings.showOnAllScreens { return NSScreen.screens }
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) { return [notched] }
        return [NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
    }

    private func rebuild() {
        let screens = targetScreens()
        let wanted = Set(screens.compactMap(\.displayID))
        for (id, instance) in instances where !wanted.contains(id) {
            instance.close()
            instances[id] = nil
        }
        for screen in screens {
            guard let id = screen.displayID else { continue }
            if let instance = instances[id] {
                instance.update(screen: screen)
            } else {
                instances[id] = NotchInstance(screen: screen, environment: environment)
            }
        }
    }
}

/// One notch window on one screen, with its hover behavior.
@MainActor
final class NotchInstance {
    let viewModel: NotchViewModel
    private let window = NotchPanel()
    private let environment: AppEnvironment
    private var screen: NSScreen
    var pointerLocation: () -> NSPoint = { NSEvent.mouseLocation }
    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []

    init(screen: NSScreen, environment: AppEnvironment) {
        self.screen = screen
        self.environment = environment
        viewModel = NotchViewModel(environment: environment, metrics: screen.metrics(for: environment.settings.capsuleSize))

        let root = NotchRootView(viewModel: viewModel)
            .environmentObject(environment.settings)
            .environmentObject(environment.transient)
            .environmentObject(environment.nowPlaying)
            .environmentObject(environment.battery)
            .environmentObject(environment.calendar)
            .environmentObject(environment.weather)
            .environmentObject(environment.timer)
            .environmentObject(environment.caffeinate)
        let hosting = FirstMouseHostingView(rootView: AnyView(root))
        hosting.sizingOptions = []
        window.contentView = hosting

        viewModel.$isExpanded
            .sink { [weak self] expanded in
                MainActor.assumeIsolated { self?.window.ignoresMouseEvents = !expanded }
            }
            .store(in: &cancellables)

        position()
        syncVisibility()
    }

    func update(screen: NSScreen) {
        self.screen = screen
        viewModel.metrics = screen.metrics(for: environment.settings.capsuleSize)
        position()
        syncVisibility()
    }

    var isVisible: Bool { window.isVisible }

    private func syncVisibility() {
        if viewModel.isExpanded || environment.settings.visibility == .always {
            if !window.isVisible { window.orderFrontRegardless() }
        } else {
            window.orderOut(nil)
        }
    }

    func close() {
        openTask?.cancel()
        closeTask?.cancel()
        window.orderOut(nil)
        window.close()
    }

    private func position() {
        let size = viewModel.metrics.windowSize
        let frame = screen.frame
        window.setFrame(
            NSRect(x: frame.midX - size.width / 2, y: frame.maxY - size.height, width: size.width, height: size.height),
            display: true
        )
    }

    /// Screen-space area that keeps the notch open (or opens it).
    private var hoverRect: NSRect {
        let size = viewModel.metrics.hoverSize(for: viewModel.isExpanded ? .expanded : viewModel.presentation)
        let frame = screen.frame
        // A hidden island must never activate over browser tabs or a compact media HUD.
        if !viewModel.isExpanded && environment.settings.visibility == .hover {
            return NSRect(x: frame.midX - 90, y: frame.maxY - 4, width: 180, height: 4.01)
        }
        var rect = NSRect(x: frame.midX - size.width / 2, y: frame.maxY - size.height, width: size.width, height: size.height + 2)
        if viewModel.isExpanded {
            rect = rect.insetBy(dx: -12, dy: -12)
        } else {
            rect = rect.insetBy(dx: -6, dy: 0)
            rect.origin.y -= 4
            rect.size.height += 4
        }
        return rect
    }

    func mouseMoved(to location: NSPoint) {
        if hoverRect.contains(location) {
            closeTask?.cancel()
            closeTask = nil
            guard !viewModel.isExpanded, openTask == nil else { return }
            let delay = environment.settings.hoverDelay
            openTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled else { return }
                self.openTask = nil
                if self.hoverRect.contains(self.pointerLocation()) { self.expand() }
            }
        } else {
            openTask?.cancel()
            openTask = nil
            guard viewModel.isExpanded, closeTask == nil else { return }
            closeTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(160))
                guard let self, !Task.isCancelled else { return }
                self.closeTask = nil
                if !self.hoverRect.contains(self.pointerLocation()) { self.collapse() }
            }
        }
    }

    private func expand() {
        viewModel.isExpanded = true
        syncVisibility()
        if environment.settings.hapticsOnOpen {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }
    }

    private func collapse() {
        viewModel.isExpanded = false
        syncVisibility()
    }
}
