import NotchMioCore
import ServiceManagement
import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let environment = AppEnvironment.shared
            let view = SettingsView()
                .environmentObject(environment.settings)
                .environmentObject(environment.nowPlaying)
                .environmentObject(environment.calendar)
                .environmentObject(environment.weather)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "NotchMio Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label("General", systemImage: "gearshape") }
            ActivitySettings().tabItem { Label("Activities", systemImage: "music.note") }
            WidgetSettings().tabItem { Label("Widgets", systemImage: "calendar") }
            AboutSettings().tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 500, height: 475)
    }
}

private struct GeneralSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                Toggle("Show menu bar icon", isOn: Binding(get: { settings.visibility != .always || showMenuBarIcon }, set: { showMenuBarIcon = $0 }))
                    .disabled(settings.visibility != .always)
                Toggle("Show on every display", isOn: $settings.showOnAllScreens)
            }
            Section("Island") {
                Picker("Visibility", selection: $settings.visibility) {
                    Text("On hover").tag(AppSettings.Visibility.hover)
                    Text("Always visible").tag(AppSettings.Visibility.always)
                    Text("Menu bar only").tag(AppSettings.Visibility.menu)
                }
                .pickerStyle(.segmented)
                .onChange(of: settings.visibility) { _, mode in
                    if mode != .always { showMenuBarIcon = true }
                }
                if settings.visibility == .hover {
                    Text("Move the pointer to the top center of the screen to open the island.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(settings.visibility == .menu
                         ? "The island appears and disappears with the macOS menu bar."
                         : "Keep the island visible even when the menu bar is hidden.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Picker("Capsule size", selection: $settings.capsuleSize) {
                    ForEach(NotchMetrics.CapsuleSize.allCases, id: \.self) { size in
                        Text(size.rawValue.capitalized).tag(size)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(settings.visibility == .hover)
            }
            Section("Notch") {
                LabeledContent("Open after hovering") {
                    Picker("", selection: $settings.hoverDelay) {
                        Text("Instantly").tag(0.0)
                        Text("0.1 s").tag(0.12)
                        Text("0.3 s").tag(0.3)
                        Text("0.6 s").tag(0.6)
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
                Toggle("Haptic feedback when opening", isOn: $settings.hapticsOnOpen)
            }
        }
        .formStyle(.grouped)
    }
}

private struct ActivitySettings: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var nowPlaying: NowPlayingService

    var body: some View {
        Form {
            Section {
                Toggle("Now Playing", isOn: $settings.nowPlayingEnabled)
                LabeledContent("Source", value: nowPlaying.sourceName)
                    .foregroundStyle(.secondary)
                Toggle("Timer", isOn: $settings.timerEnabled)
            } header: {
                Text("Live activities")
            } footer: {
                Text("Live activities stay next to the notch while they run.")
            }
            Section {
                Toggle("Volume", isOn: $settings.volumeHUDEnabled)
                Toggle("Display brightness", isOn: $settings.brightnessHUDEnabled)
                Toggle("Charging and low battery", isOn: $settings.batteryAlertsEnabled)
                Stepper("Low battery warning at \(settings.lowBatteryThreshold)%", value: $settings.lowBatteryThreshold, in: 5...50, step: 5)
                    .disabled(!settings.batteryAlertsEnabled)
            } header: {
                Text("HUD")
            } footer: {
                Text("macOS still shows its own volume and brightness overlay as well.")
            }
        }
        .formStyle(.grouped)
    }
}

private struct WidgetSettings: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var calendar: CalendarService

    var body: some View {
        Form {
            Section("Calendar") {
                Toggle("Show upcoming events", isOn: $settings.calendarEnabled)
                Picker("Remind me before events", selection: $settings.eventReminderMinutes) {
                    Text("Never").tag(0)
                    Text("1 minute").tag(1)
                    Text("5 minutes").tag(5)
                    Text("10 minutes").tag(10)
                    Text("15 minutes").tag(15)
                }
                .disabled(!settings.calendarEnabled)
                if calendar.access == .denied {
                    Button("Grant calendar access…") { CalendarService.openPrivacySettings() }
                }
            }
            Section {
                Toggle("Show weather", isOn: $settings.weatherEnabled)
                TextField("City", text: $settings.weatherCity, prompt: Text("Use my location"))
                    .disabled(!settings.weatherEnabled)
                Picker("Unit", selection: $settings.temperatureUnit) {
                    Text("Celsius").tag(TemperatureUnit.celsius)
                    Text("Fahrenheit").tag(TemperatureUnit.fahrenheit)
                }
                .pickerStyle(.segmented)
                .disabled(!settings.weatherEnabled)
            } header: {
                Text("Weather")
            } footer: {
                Text("Weather data by Open-Meteo.com (CC BY 4.0).")
            }
        }
        .formStyle(.grouped)
    }
}

private struct AboutSettings: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "capsule.fill")
                .font(.system(size: 44))
                .foregroundStyle(.linearGradient(colors: [.indigo, .cyan], startPoint: .leading, endPoint: .trailing))
            Text("NotchMio").font(.title.bold())
            Text("Version \(version)").foregroundStyle(.secondary)
            Text("A fast, open-source home for your MacBook's notch.")
                .multilineTextAlignment(.center)
            Spacer().frame(height: 8)
            Text("Now playing via mediaremote-adapter (BSD-3-Clause) · Weather by Open-Meteo")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
