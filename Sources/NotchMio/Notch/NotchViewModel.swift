import Combine
import Foundation
import NotchMioCore

enum NotchTab: String, CaseIterable {
    case home, timer

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .timer: return "timer"
        }
    }
}

/// State of one notch (one per screen). Decides what is shown from the shared services.
@MainActor
final class NotchViewModel: ObservableObject {
    @Published var metrics: NotchMetrics
    @Published var isExpanded = false
    @Published var tab: NotchTab = .home
    @Published private(set) var presentation: NotchPresentation = .idle

    let environment: AppEnvironment
    private var cancellables: Set<AnyCancellable> = []

    init(environment: AppEnvironment, metrics: NotchMetrics) {
        self.environment = environment
        self.metrics = metrics

        let triggers: [AnyPublisher<Void, Never>] = [
            $isExpanded.map { _ in () }.eraseToAnyPublisher(),
            environment.transient.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            environment.nowPlaying.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            environment.timer.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            environment.settings.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
        ]
        // objectWillChange fires before the value changes, so read the new state on the next run loop turn.
        Publishers.MergeMany(triggers)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.recompute() } }
            .store(in: &cancellables)
        recompute()
    }

    var size: CGSize { metrics.size(for: presentation) }

    private func recompute() {
        let settings = environment.settings
        if !settings.timerEnabled && tab == .timer { tab = .home }
        let next = NotchPresentation.resolve(
            isExpanded: isExpanded,
            hud: environment.transient.current?.hudKind,
            musicPlaying: settings.nowPlayingEnabled && environment.nowPlaying.isPlaying,
            timerActive: settings.timerEnabled && environment.timer.isActive
        )
        if next != presentation { presentation = next }
    }
}
