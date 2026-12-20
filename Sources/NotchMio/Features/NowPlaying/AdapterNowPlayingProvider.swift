import Foundation
import NotchMioCore

/// Reads now-playing data through `mediaremote-adapter` (BSD-3-Clause, github.com/ungive/mediaremote-adapter).
///
/// Since macOS 15.4 only entitled processes may read MediaRemote. The adapter runs a small framework
/// inside `/usr/bin/perl`, which is entitled, and streams JSON lines on stdout. This works for every
/// player that reports to Control Center: Spotify, Music, browsers, Podcasts, VLC, IINA...
final class AdapterNowPlayingProvider: NowPlayingProvider {
    var onUpdate: (@MainActor (NowPlayingInfo?) -> Void)?
    var onFailure: (@MainActor () -> Void)?
    let name = "MediaRemote adapter"

    private let script: URL
    private let framework: URL
    private let queue = DispatchQueue(label: "dev.notchmio.nowplaying.adapter")
    private let commands = DispatchQueue(label: "dev.notchmio.nowplaying.commands", qos: .userInitiated)
    private var process: Process?
    private var buffer = LineBuffer()
    private var state = AdapterStreamState()
    private var isStopping = false
    private var quickFailures = 0
    private var launchedAt = Date()

    /// Finds the adapter bundled by `scripts/build-app.sh`: the script in Resources, the framework in Frameworks.
    static func locateBundled() -> AdapterNowPlayingProvider? {
        guard
            let script = Bundle.main.url(forResource: "mediaremote-adapter", withExtension: "pl"),
            let frameworks = Bundle.main.privateFrameworksURL
        else { return nil }
        let framework = frameworks.appendingPathComponent("MediaRemoteAdapter.framework")
        guard FileManager.default.fileExists(atPath: framework.path) else { return nil }
        return AdapterNowPlayingProvider(script: script, framework: framework)
    }

    init(script: URL, framework: URL) {
        self.script = script
        self.framework = framework
    }

    func start() {
        queue.async {
            self.isStopping = false
            self.quickFailures = 0
            self.launch()
        }
    }

    func stop() {
        queue.async {
            self.isStopping = true
            self.process?.terminate()
            self.process = nil
        }
    }

    func send(_ command: MediaCommand) {
        run(["send", String(command.rawValue)])
    }

    func seek(to seconds: TimeInterval) {
        run(["seek", String(Int64(max(0, seconds) * 1_000_000))])
    }

    // MARK: - Streaming (all on `queue`)

    private func launch() {
        guard !isStopping else { return }
        buffer = LineBuffer()
        state = AdapterStreamState()

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path, "stream", "--micros", "--debounce=40"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            self?.queue.async { self?.consume(data) }
        }
        process.terminationHandler = { [weak self] _ in
            self?.queue.async { self?.didTerminate() }
        }

        do {
            launchedAt = Date()
            try process.run()
            self.process = process
        } catch {
            NSLog("NotchMio: could not start mediaremote-adapter: \(error)")
            reportFailure()
        }
    }

    private func consume(_ data: Data) {
        for line in buffer.append(data) {
            if case .changed(let info) = state.apply(line: line) {
                onMain { [weak self] in self?.onUpdate?(info) }
            }
        }
    }

    private func didTerminate() {
        process = nil
        guard !isStopping else { return }
        if Date().timeIntervalSince(launchedAt) < 3 {
            quickFailures += 1
        } else {
            quickFailures = 0
        }
        if quickFailures >= 3 {
            reportFailure()
            return
        }
        queue.asyncAfter(deadline: .now() + 1) { [weak self] in self?.launch() }
    }

    private func reportFailure() {
        onMain { [weak self] in self?.onFailure?() }
    }

    private func run(_ arguments: [String]) {
        let script = script.path
        let framework = framework.path
        commands.async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
            process.arguments = [script, framework] + arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                NSLog("NotchMio media command failed: %@", error.localizedDescription)
            }
        }
    }
}
