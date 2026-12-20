import AppKit
import NotchMioCore
import SwiftUI

struct NowPlayingCard: View {
    @EnvironmentObject private var nowPlaying: NowPlayingService

    var body: some View {
        if let info = nowPlaying.info {
            HStack(alignment: .top, spacing: 14) {
                ArtworkView(image: nowPlaying.artwork, cornerRadius: 12)
                    .frame(width: 80, height: 80)
                    .shadow(color: Color(nsColor: nowPlaying.accentColor).opacity(0.22), radius: 7)
                    .onTapGesture { openPlayer(info.bundleIdentifier) }
                    .help("Open player")

                VStack(alignment: .leading, spacing: 5) {
                    Text(info.title)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                        .help(info.title)
                    Text(info.artist.isEmpty ? info.album : info.artist)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    ProgressScrubber(info: info, tint: Color(nsColor: nowPlaying.accentColor)) { nowPlaying.seek(to: $0) }
                        .padding(.top, 2)
                    HStack(spacing: 19) {
                        ControlButton(symbol: "backward.fill", size: 15) { nowPlaying.send(.previousTrack) }
                        ControlButton(symbol: info.isPlaying ? "pause.fill" : "play.fill", size: 21) { nowPlaying.send(.togglePlayPause) }
                        ControlButton(symbol: "forward.fill", size: 15) { nowPlaying.send(.nextTrack) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
        } else {
            HStack(spacing: 12) {
                ArtworkView(image: nil, cornerRadius: 12).frame(width: 80, height: 80)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nothing playing").font(.system(size: 14, weight: .semibold))
                    Text("Play something in Spotify, Music or a browser.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func openPlayer(_ bundleID: String?) {
        guard let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

struct ControlButton: View {
    let symbol: String
    let size: CGFloat
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size + 14, height: size + 10)
                .contentShape(Rectangle())
                .scaleEffect(isHovering ? 1.12 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
    }
}

/// Progress bar with elapsed / remaining time. Click or drag to seek.
struct ProgressScrubber: View {
    let info: NowPlayingInfo
    let tint: Color
    let onSeek: (TimeInterval) -> Void
    @State private var dragFraction: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let duration = info.duration ?? 0
            let fraction = dragFraction ?? info.progress(at: context.date) ?? 0
            VStack(spacing: 3) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.16))
                        Capsule().fill(tint).frame(width: max(4, proxy.size.width * fraction))
                    }
                    .frame(height: dragFraction == nil ? 4 : 6)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard duration > 0 else { return }
                                dragFraction = min(1, max(0, value.location.x / proxy.size.width))
                            }
                            .onEnded { _ in
                                if let dragFraction, duration > 0 { onSeek(dragFraction * duration) }
                                dragFraction = nil
                            }
                    )
                }
                .frame(height: 10)
                HStack {
                    Text(DurationFormatter.clock(fraction * duration))
                    Spacer()
                    Text(duration > 0 ? "-" + DurationFormatter.clock(duration - fraction * duration) : "")
                }
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
            }
        }
    }
}
