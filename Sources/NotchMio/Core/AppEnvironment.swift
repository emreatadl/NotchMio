import AppKit
import Combine
import NotchMioCore

/// Owns every service and the notch. One instance for the app's lifetime.
@MainActor
final class AppEnvironment: ObservableObject {
    static let shared = AppEnvironment()

    let settings = AppSettings.shared
    let transient = TransientCenter()
    let nowPlaying = NowPlayingService()
    let volume = VolumeMonitor()
    let brightness = BrightnessMonitor()
    let battery = BatteryMonitor()
    let calendar = CalendarService()
    let weather = WeatherService()
    let timer = TimerService()
    let caffeinate = CaffeinateService()

    private(set) lazy var notch = NotchController(environment: self)
    private var cancellables: Set<AnyCancellable> = []
    private var started = false

    private init() {}

    func start() {
        guard !started else { return }
        started = true

        volume.onChange = { [weak self] level, muted in
            guard let self, self.settings.volumeHUDEnabled else { return }
            self.transient.show(.volume(level: level, muted: muted))
        }
        brightness.onChange = { [weak self] level in
            guard let self, self.settings.brightnessHUDEnabled else { return }
            self.transient.show(.brightness(level: level))
        }
        battery.onEvent = { [weak self] event in
            guard let self, self.settings.batteryAlertsEnabled else { return }
            switch event {
            case .pluggedIn(let level):
                self.transient.show(.battery(level: level, charging: true), for: 2.5)
            case .low(let level):
                self.transient.show(.message(symbol: "battery.25percent", title: "Low battery", detail: "\(level)% remaining"), for: 4)
            }
        }
        battery.lowThreshold = { [weak self] in self?.settings.lowBatteryThreshold ?? 20 }
        timer.onFinish = { [weak self] in
            self?.transient.show(.message(symbol: "timer", title: "Time's up", detail: nil), for: 5)
            NSSound(named: "Glass")?.play()
        }
        calendar.onReminder = { [weak self] event in
            self?.transient.show(.message(
                symbol: "calendar",
                title: event.title,
                detail: DurationFormatter.relative(until: event.start)
            ), for: 5)
        }
        calendar.reminderMinutes = { [weak self] in self?.settings.eventReminderMinutes ?? 5 }
        caffeinate.onChange = { [weak self] active in
            self?.transient.show(.message(
                symbol: active ? "cup.and.saucer.fill" : "cup.and.saucer",
                title: active ? "Keeping awake" : "Sleep allowed",
                detail: nil
            ), for: 1.6)
        }

        volume.start()
        brightness.start()
        battery.start()

        // Services that need a permission or the network follow their setting.
        settings.$nowPlayingEnabled.removeDuplicates().sink { [weak self] enabled in
            MainActor.assumeIsolated {
                if enabled { self?.nowPlaying.start() } else { self?.nowPlaying.stop() }
            }
        }.store(in: &cancellables)
        settings.$calendarEnabled.removeDuplicates().sink { [weak self] enabled in
            MainActor.assumeIsolated {
                if enabled { self?.calendar.start() } else { self?.calendar.stop() }
            }
        }.store(in: &cancellables)
        Publishers.CombineLatest3(settings.$weatherEnabled, settings.$weatherCity, settings.$temperatureUnit)
            .debounce(for: .seconds(0.8), scheduler: RunLoop.main)
            .sink { [weak self] enabled, city, unit in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if enabled {
                        self.weather.configure(city: city, unit: unit)
                    } else {
                        self.weather.stop()
                    }
                }
            }
            .store(in: &cancellables)

        notch.start()
    }

    func stop() {
        caffeinate.deactivate(notify: false)
        nowPlaying.stop()
    }
}
