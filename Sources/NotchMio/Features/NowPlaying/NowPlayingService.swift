import AppKit
import NotchMioCore

/// Publishes the current track and forwards media commands to the active provider.
@MainActor
final class NowPlayingService: ObservableObject {
    @Published private(set) var info: NowPlayingInfo?
    @Published private(set) var artwork: NSImage?
    /// A readable color taken from the artwork, used to tint the visualizer.
    @Published private(set) var accentColor: NSColor = .white
    @Published private(set) var sourceName: String = "Off"

    var isPlaying: Bool { info?.isPlaying == true }

    private var provider: NowPlayingProvider?
    private var lastArtworkData: Data?

    func start() {
        guard provider == nil else { return }
        if let adapter = AdapterNowPlayingProvider.locateBundled() {
            use(adapter)
        } else {
            use(AppleScriptNowPlayingProvider())
        }
    }

    func stop() {
        provider?.stop()
        provider = nil
        sourceName = "Off"
        apply(nil)
    }

    func send(_ command: MediaCommand) {
        // Flip the play state right away; the provider's next update confirms it.
        if command == .togglePlayPause, var current = info {
            current.elapsedTime = current.elapsed()
            current.timestamp = Date()
            current.isPlaying.toggle()
            info = current
        }
        provider?.send(command)
    }

    func seek(to seconds: TimeInterval) {
        if var current = info {
            current.elapsedTime = seconds
            current.timestamp = Date()
            info = current
        }
        provider?.seek(to: seconds)
    }

    func use(_ provider: NowPlayingProvider) {
        self.provider?.stop()
        self.provider = provider
        sourceName = provider.name
        provider.onUpdate = { [weak self, weak provider] info in
            guard let self, let provider, self.provider === provider else { return }
            self.apply(info)
        }
        provider.onFailure = { [weak self, weak provider] in
            guard let self, let provider, provider === self.provider, provider is AdapterNowPlayingProvider else { return }
            NSLog("NotchMio: mediaremote-adapter keeps failing, falling back to AppleScript")
            self.use(AppleScriptNowPlayingProvider())
        }
        provider.start()
    }

    private func apply(_ new: NowPlayingInfo?) {
        if new?.artworkData != lastArtworkData || new?.trackKey != info?.trackKey {
            lastArtworkData = new?.artworkData
            if let data = new?.artworkData, let image = NSImage(data: data) {
                artwork = image
                accentColor = image.accentColor ?? .white
            } else {
                artwork = nil
                accentColor = .white
            }
        }
        if new != info { info = new }
    }
}

extension NSImage {
    /// Average color of the image, lifted so it stays visible on black.
    var accentColor: NSColor? {
        guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drawn: Bool = pixel.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else { return nil }
        let average = NSColor(
            srgbRed: CGFloat(pixel[0]) / 255,
            green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255,
            alpha: 1
        )
        guard let hsb = average.usingColorSpace(.deviceRGB) else { return average }
        return NSColor(
            hue: hsb.hueComponent,
            saturation: min(1, hsb.saturationComponent * 1.2),
            brightness: max(0.75, hsb.brightnessComponent),
            alpha: 1
        )
    }
}
