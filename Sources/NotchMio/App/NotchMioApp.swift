import SwiftUI

@main
struct NotchMioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true

    @AppStorage("islandVisibility") private var visibility = "hover"

    var body: some Scene {
        MenuBarExtra("NotchMio", systemImage: "capsule.fill", isInserted: Binding(
            get: { visibility != "always" || showMenuBarIcon },
            set: { showMenuBarIcon = $0 || visibility != "always" }
        )) {
            MenuBarContent()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Agent app: no Dock icon even when started with `swift run` (without Info.plist's LSUIElement).
        NSApp.setActivationPolicy(.accessory)
        let env = AppEnvironment.shared
        env.start()
        // Opt-in launch check. Never log coordinates, titles or event details.
        if CommandLine.arguments.contains("--diagnostics") {
            Task { @MainActor in
                for delay in [3, 12, 30] {
                    try? await Task.sleep(for: .seconds(delay))
                    let panelCount = NSApp.windows.filter { $0 is NotchPanel && $0.isVisible }.count
                    let physical = NSScreen.screens.contains { $0.notchMetrics.hasPhysicalNotch }
                    let weather: String
                    switch env.weather.status {
                    case .failed: weather = "failed"
                    default: weather = String(describing: env.weather.status)
                    }
                    let summary = "panels=\(panelCount) physical=\(physical) calendar=\(env.calendar.access) events=\(!env.calendar.events.isEmpty) weather=\(weather) media=\(env.nowPlaying.sourceName) track=\(env.nowPlaying.info != nil)"
                    FileHandle.standardOutput.write(Data((summary + "\n").utf8))
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppEnvironment.shared.stop()
    }
}

@MainActor
private struct MenuBarContent: View {
    @ObservedObject private var caffeinate = AppEnvironment.shared.caffeinate
    @ObservedObject private var nowPlaying = AppEnvironment.shared.nowPlaying

    var body: some View {
        if let info = nowPlaying.info {
            Text("\(info.isPlaying ? "▶︎" : "❚❚") \(info.title)")
            Button(info.isPlaying ? "Pause" : "Play") { nowPlaying.send(.togglePlayPause) }
            Button("Next Track") { nowPlaying.send(.nextTrack) }
            Divider()
        }
        Button(caffeinate.isActive ? "Allow Sleep" : "Keep Awake") { caffeinate.toggle() }
        Menu("Keep Awake For") {
            Button("15 Minutes") { caffeinate.activate(for: 15 * 60) }
            Button("1 Hour") { caffeinate.activate(for: 3600) }
            Button("2 Hours") { caffeinate.activate(for: 7200) }
        }
        Divider()
        Button("Settings…") { SettingsWindowController.shared.show() }
            .keyboardShortcut(",")
        Button("Quit NotchMio") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
