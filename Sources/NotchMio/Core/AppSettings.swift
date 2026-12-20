import Foundation
import NotchMioCore

/// User preferences, persisted in UserDefaults. Every property publishes its changes.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    // General
    enum Visibility: String { case hover, always, menu }
    @Published var visibility: Visibility {
        didSet { defaults.set(visibility.rawValue, forKey: "islandVisibility") }
    }
    @Published var capsuleSize: NotchMetrics.CapsuleSize {
        didSet { defaults.set(capsuleSize.rawValue, forKey: "capsuleSize") }
    }
    @Published var hoverDelay: Double { didSet { defaults.set(hoverDelay, forKey: Keys.hoverDelay) } }
    @Published var hapticsOnOpen: Bool { didSet { defaults.set(hapticsOnOpen, forKey: Keys.haptics) } }
    @Published var showOnAllScreens: Bool { didSet { defaults.set(showOnAllScreens, forKey: Keys.allScreens) } }

    // Live activities
    @Published var nowPlayingEnabled: Bool { didSet { defaults.set(nowPlayingEnabled, forKey: Keys.nowPlaying) } }
    @Published var timerEnabled: Bool { didSet { defaults.set(timerEnabled, forKey: Keys.timer) } }

    // HUD
    @Published var volumeHUDEnabled: Bool { didSet { defaults.set(volumeHUDEnabled, forKey: Keys.volumeHUD) } }
    @Published var brightnessHUDEnabled: Bool { didSet { defaults.set(brightnessHUDEnabled, forKey: Keys.brightnessHUD) } }
    @Published var batteryAlertsEnabled: Bool { didSet { defaults.set(batteryAlertsEnabled, forKey: Keys.battery) } }
    @Published var lowBatteryThreshold: Int { didSet { defaults.set(lowBatteryThreshold, forKey: Keys.lowBattery) } }

    // Calendar & weather
    @Published var calendarEnabled: Bool { didSet { defaults.set(calendarEnabled, forKey: Keys.calendar) } }
    @Published var eventReminderMinutes: Int { didSet { defaults.set(eventReminderMinutes, forKey: Keys.eventReminder) } }
    @Published var weatherEnabled: Bool { didSet { defaults.set(weatherEnabled, forKey: Keys.weather) } }
    /// Empty means "use my location".
    @Published var weatherCity: String { didSet { defaults.set(weatherCity, forKey: Keys.weatherCity) } }
    @Published var temperatureUnit: TemperatureUnit { didSet { defaults.set(temperatureUnit.rawValue, forKey: Keys.unit) } }

    private init() {
        defaults.register(defaults: [
            Keys.hoverDelay: 0.12,
            Keys.haptics: true,
            Keys.allScreens: false,
            Keys.nowPlaying: true,
            Keys.timer: true,
            Keys.volumeHUD: true,
            Keys.brightnessHUD: true,
            Keys.battery: true,
            Keys.lowBattery: 20,
            Keys.calendar: true,
            Keys.eventReminder: 5,
            Keys.weather: true,
            Keys.weatherCity: "",
            Keys.unit: Locale.current.measurementSystem == .us ? TemperatureUnit.fahrenheit.rawValue : TemperatureUnit.celsius.rawValue,
        ])
        visibility = Visibility(rawValue: defaults.string(forKey: "islandVisibility") ?? "")
            ?? (defaults.bool(forKey: "menuBarOnly") ? .menu : .hover)
        capsuleSize = NotchMetrics.CapsuleSize(rawValue: defaults.string(forKey: "capsuleSize") ?? "") ?? .small
        hoverDelay = defaults.double(forKey: Keys.hoverDelay)
        hapticsOnOpen = defaults.bool(forKey: Keys.haptics)
        showOnAllScreens = defaults.bool(forKey: Keys.allScreens)
        nowPlayingEnabled = defaults.bool(forKey: Keys.nowPlaying)
        timerEnabled = defaults.bool(forKey: Keys.timer)
        volumeHUDEnabled = defaults.bool(forKey: Keys.volumeHUD)
        brightnessHUDEnabled = defaults.bool(forKey: Keys.brightnessHUD)
        batteryAlertsEnabled = defaults.bool(forKey: Keys.battery)
        lowBatteryThreshold = defaults.integer(forKey: Keys.lowBattery)
        calendarEnabled = defaults.bool(forKey: Keys.calendar)
        eventReminderMinutes = defaults.integer(forKey: Keys.eventReminder)
        weatherEnabled = defaults.bool(forKey: Keys.weather)
        weatherCity = defaults.string(forKey: Keys.weatherCity) ?? ""
        temperatureUnit = TemperatureUnit(rawValue: defaults.string(forKey: Keys.unit) ?? "") ?? .celsius
    }

    private enum Keys {
        static let hoverDelay = "hoverDelay"
        static let haptics = "hapticsOnOpen"
        static let allScreens = "showOnAllScreens"
        static let nowPlaying = "nowPlayingEnabled"
        static let timer = "timerEnabled"
        static let volumeHUD = "volumeHUDEnabled"
        static let brightnessHUD = "brightnessHUDEnabled"
        static let battery = "batteryAlertsEnabled"
        static let lowBattery = "lowBatteryThreshold"
        static let calendar = "calendarEnabled"
        static let eventReminder = "eventReminderMinutes"
        static let weather = "weatherEnabled"
        static let weatherCity = "weatherCity"
        static let unit = "temperatureUnit"
    }
}
