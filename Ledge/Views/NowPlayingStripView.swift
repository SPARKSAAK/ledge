import AppKit
import SwiftUI

/// Compact `44pt` Now Playing strip rendered at the bottom of `ExpandedTrayView`
/// **only** when `playbackState == .playing`.
struct NowPlayingStripView: View {
    let nowPlayingService: NowPlayingService

    var body: some View {
        if nowPlayingService.playbackState == .playing,
           let track = nowPlayingService.activeTrack {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    artworkView(data: track.artworkData, size: 32, cornerRadius: 6)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.95))
                            .lineLimit(1)

                        if !track.artist.isEmpty {
                            Text(track.artist)
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(Color.white.opacity(0.55))
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 6)

                    HStack(spacing: 10) {
                        Button {
                            nowPlayingService.togglePlayPause()
                        } label: {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.88))
                                .frame(width: 24, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            nowPlayingService.nextTrack()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.white.opacity(0.88))
                                .frame(width: 24, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.14))
                            .frame(height: 2)

                        Capsule()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: max(0, geo.size.width * track.progress), height: 2)
                    }
                }
                .frame(height: 2)
            }
            .frame(height: 44)
        }
    }

    @ViewBuilder
    private func artworkView(data: Data?, size: CGFloat, cornerRadius: CGFloat) -> some View {
        if let data, let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.42, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.45))
                )
        }
    }
}
