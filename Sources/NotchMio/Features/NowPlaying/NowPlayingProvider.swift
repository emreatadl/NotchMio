import Foundation
import NotchMioCore

/// A source of now-playing data and a way to control the player behind it.
protocol NowPlayingProvider: AnyObject {
    /// Called on the main actor with every change. nil means nothing is playing.
    var onUpdate: (@MainActor (NowPlayingInfo?) -> Void)? { get set }
    /// Called on the main actor when the provider cannot work at all (so the service can fall back).
    var onFailure: (@MainActor () -> Void)? { get set }
    var name: String { get }
    func start()
    func stop()
    func send(_ command: MediaCommand)
    func seek(to seconds: TimeInterval)
}
