import Foundation

/// A snapshot of what is currently playing, independent of where it came from.
public struct NowPlayingInfo: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var bundleIdentifier: String?
    public var isPlaying: Bool
    /// Track length in seconds, when known.
    public var duration: TimeInterval?
    /// Elapsed time in seconds, as sampled at `timestamp`.
    public var elapsedTime: TimeInterval?
    /// When `elapsedTime` was sampled.
    public var timestamp: Date?
    public var playbackRate: Double
    public var artworkData: Data?

    public init(
        title: String,
        artist: String = "",
        album: String = "",
        bundleIdentifier: String? = nil,
        isPlaying: Bool,
        duration: TimeInterval? = nil,
        elapsedTime: TimeInterval? = nil,
        timestamp: Date? = nil,
        playbackRate: Double = 1,
        artworkData: Data? = nil
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.bundleIdentifier = bundleIdentifier
        self.isPlaying = isPlaying
        self.duration = duration
        self.elapsedTime = elapsedTime
        self.timestamp = timestamp
        self.playbackRate = playbackRate
        self.artworkData = artworkData
    }

    /// Elapsed playback time extrapolated to `now`, clamped to the track length.
    public func elapsed(at now: Date = Date()) -> TimeInterval {
        guard var value = elapsedTime else { return 0 }
        if isPlaying, let timestamp {
            value += now.timeIntervalSince(timestamp) * (playbackRate == 0 ? 1 : playbackRate)
        }
        if let duration, duration > 0 { value = min(value, duration) }
        return max(0, value)
    }

    /// Progress in 0...1, or nil when the duration is unknown.
    public func progress(at now: Date = Date()) -> Double? {
        guard let duration, duration > 0 else { return nil }
        return elapsed(at: now) / duration
    }

    /// Identity of the track, ignoring playback state. Used to detect track changes.
    public var trackKey: String { "\(bundleIdentifier ?? "")|\(title)|\(artist)|\(album)" }
}

/// Media commands, numbered like MediaRemote's `MRCommand`, which the adapter's `send` expects.
public enum MediaCommand: Int, Sendable {
    case play = 0
    case pause = 1
    case togglePlayPause = 2
    case nextTrack = 4
    case previousTrack = 5
}

/// Folds the JSON lines printed by `mediaremote-adapter.pl stream --micros`
/// (full payloads and diffs) into a current `NowPlayingInfo`.
public struct AdapterStreamState {
    private var payload: [String: Any] = [:]

    public init() {}

    /// Applies one line of output. Returns the new state, or `.ignored` if the line was not a data message.
    public mutating func apply(line: Data) -> Update {
        guard
            let object = try? JSONSerialization.jsonObject(with: line),
            let message = object as? [String: Any],
            (message["type"] as? String) == "data",
            let incoming = message["payload"] as? [String: Any]
        else { return .ignored }

        let isDiff = (message["diff"] as? Bool) ?? false
        if !isDiff { payload = [:] }
        for (key, value) in incoming {
            if value is NSNull { payload.removeValue(forKey: key) } else { payload[key] = value }
        }
        return .changed(Self.info(from: payload))
    }

    public enum Update: Equatable {
        case ignored
        case changed(NowPlayingInfo?)
    }

    /// Builds an info value from a (merged) adapter payload. Returns nil for empty or untitled media.
    public static func info(from payload: [String: Any]) -> NowPlayingInfo? {
        guard let title = payload["title"] as? String, !title.isEmpty else { return nil }

        func seconds(_ microsKey: String, _ plainKey: String) -> TimeInterval? {
            if let micros = number(payload[microsKey]) { return micros / 1_000_000 }
            return number(payload[plainKey])
        }

        var timestamp: Date?
        if let micros = number(payload["timestampEpochMicros"]) {
            timestamp = Date(timeIntervalSince1970: micros / 1_000_000)
        }

        var artwork: Data?
        if let base64 = payload["artworkData"] as? String {
            artwork = Data(base64Encoded: base64, options: .ignoreUnknownCharacters)
        }

        return NowPlayingInfo(
            title: title,
            artist: payload["artist"] as? String ?? "",
            album: payload["album"] as? String ?? "",
            bundleIdentifier: payload["bundleIdentifier"] as? String,
            isPlaying: payload["playing"] as? Bool ?? false,
            duration: seconds("durationMicros", "duration"),
            elapsedTime: seconds("elapsedTimeMicros", "elapsedTime"),
            timestamp: timestamp,
            playbackRate: number(payload["playbackRate"]) ?? 1,
            artworkData: artwork
        )
    }

    private static func number(_ value: Any?) -> Double? {
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let number = value as? NSNumber { return number.doubleValue }
        return nil
    }
}

/// Splits a byte stream into newline-terminated lines, keeping partial data between reads.
public struct LineBuffer {
    private var pending = Data()

    public init() {}

    public mutating func append(_ chunk: Data) -> [Data] {
        pending.append(chunk)
        var lines: [Data] = []
        while let index = pending.firstIndex(of: 0x0A) {
            let line = pending[pending.startIndex..<index]
            if !line.isEmpty { lines.append(Data(line)) }
            pending.removeSubrange(pending.startIndex...index)
        }
        return lines
    }
}

/// Parses the record-separated output of NotchMio's AppleScript now-playing queries.
public enum AppleScriptNowPlayingParser {
    public static let separator = "\u{1E}"

    /// Fields: title, artist, album, duration, position, state ("playing"/"paused"/...).
    /// Spotify reports duration in milliseconds; pass `durationInMilliseconds: true` for it.
    public static func parse(
        _ output: String,
        bundleIdentifier: String,
        durationInMilliseconds: Bool,
        now: Date = Date()
    ) -> NowPlayingInfo? {
        let fields = output.components(separatedBy: separator)
        guard fields.count >= 6, !fields[0].isEmpty else { return nil }
        var duration = localeNumber(fields[3])
        if durationInMilliseconds, let value = duration { duration = value / 1000 }
        return NowPlayingInfo(
            title: fields[0],
            artist: fields[1],
            album: fields[2],
            bundleIdentifier: bundleIdentifier,
            isPlaying: fields[5].lowercased().contains("playing"),
            duration: duration,
            elapsedTime: localeNumber(fields[4]),
            timestamp: now
        )
    }

    /// AppleScript may format reals with the user's decimal separator (e.g. "12,5" in Turkish).
    static func localeNumber(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }
}
