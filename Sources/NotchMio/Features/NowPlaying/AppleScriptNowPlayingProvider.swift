import AppKit
import NotchMioCore

/// Fallback for when the adapter is not bundled: asks Spotify and Music directly through AppleScript.
/// Only players that are already running are queried, so NotchMio never launches an app by itself.
/// macOS asks the user once per player for Automation permission.
final class AppleScriptNowPlayingProvider: NowPlayingProvider {
    var onUpdate: (@MainActor (NowPlayingInfo?) -> Void)?
    var onFailure: (@MainActor () -> Void)?
    let name = "AppleScript (Spotify, Music)"

    private struct Player {
        let bundleID: String
        let durationInMilliseconds: Bool
        let reportsArtworkURL: Bool
    }

    private let players = [
        Player(bundleID: "com.spotify.client", durationInMilliseconds: true, reportsArtworkURL: true),
        Player(bundleID: "com.apple.Music", durationInMilliseconds: false, reportsArtworkURL: false),
    ]

    private let queue = DispatchQueue(label: "dev.notchmio.nowplaying.applescript")
    private var timer: DispatchSourceTimer?
    private var scripts: [String: NSAppleScript] = [:]
    private var activeBundleID: String?
    private var artworkURL: String?
    private var artworkData: Data?
    private var last: NowPlayingInfo?

    func start() {
        queue.async {
            guard self.timer == nil else { return }
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now(), repeating: .milliseconds(1500), leeway: .milliseconds(250))
            timer.setEventHandler { [weak self = self] in self?.poll() }
            timer.resume()
            self.timer = timer
        }
    }

    func stop() {
        queue.async {
            self.timer?.cancel()
            self.timer = nil
        }
    }

    func send(_ command: MediaCommand) {
        let verb: String
        switch command {
        case .play: verb = "play"
        case .pause: verb = "pause"
        case .togglePlayPause: verb = "playpause"
        case .nextTrack: verb = "next track"
        case .previousTrack: verb = "previous track"
        }
        queue.async {
            guard let id = self.activeBundleID else { return }
            self.execute("tell application id \"\(id)\" to \(verb)")
            self.poll()
        }
    }

    func seek(to seconds: TimeInterval) {
        queue.async {
            guard let id = self.activeBundleID else { return }
            self.execute("tell application id \"\(id)\" to set player position to \(String(format: "%.2f", seconds))")
            self.poll()
        }
    }

    // MARK: - Polling (on `queue`)

    private func poll() {
        var best: NowPlayingInfo?
        for player in players where isRunning(player.bundleID) {
            guard let output = query(player) else { continue }
            var fields = output.components(separatedBy: AppleScriptNowPlayingParser.separator)
            let artwork = (player.reportsArtworkURL && fields.count >= 7) ? fields.removeLast() : nil
            guard var info = AppleScriptNowPlayingParser.parse(
                fields.prefix(6).joined(separator: AppleScriptNowPlayingParser.separator),
                bundleIdentifier: player.bundleID,
                durationInMilliseconds: player.durationInMilliseconds
            ) else { continue }
            if let artwork, !artwork.isEmpty { loadArtwork(artwork) }
            if info.bundleIdentifier == "com.spotify.client" { info.artworkData = artworkData }
            if best == nil || (info.isPlaying && best?.isPlaying == false) { best = info }
        }
        activeBundleID = best?.bundleIdentifier
        guard best != last else { return }
        last = best
        onMain { [weak self] in self?.onUpdate?(best) }
    }

    private func isRunning(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    private func query(_ player: Player) -> String? {
        let source = """
        tell application id "\(player.bundleID)"
            if player state is stopped then return ""
            set sep to (ASCII character 30)
            set t to current track
            set out to (name of t) & sep & (artist of t) & sep & (album of t) & sep & ((duration of t) as string) & sep & ((player position) as string) & sep & ((player state) as string)
            \(player.reportsArtworkURL ? "set out to out & sep & (artwork url of t)" : "")
            return out
        end tell
        """
        return execute(source, cacheKey: player.bundleID)
    }

    @discardableResult
    private func execute(_ source: String, cacheKey: String? = nil) -> String? {
        let script: NSAppleScript?
        if let cacheKey, let cached = scripts[cacheKey] {
            script = cached
        } else {
            script = NSAppleScript(source: source)
            if let cacheKey { scripts[cacheKey] = script }
        }
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)
        if error != nil { return nil }
        return result?.stringValue
    }

    private func loadArtwork(_ urlString: String) {
        guard urlString != artworkURL, let url = URL(string: urlString) else { return }
        artworkURL = urlString
        artworkData = nil
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            self?.queue.async {
                guard let self, self.artworkURL == urlString else { return }
                self.artworkData = data
                self.last = nil // force the next poll to publish the artwork
                self.poll()
            }
        }.resume()
    }
}
