import AppKit
import SwiftUI

/// Compact side-wing content flanking the physical notch (or inside the floating pill),
/// governed by `NotchPriorityResolver` (Calendar `<= 15m` > Due To-Do > Now Playing).
struct ClosedWingView: View {
    let calendarService: CalendarService
    let todoService: TodoService
    let nowPlayingService: NowPlayingService
    let metrics: NotchDisplayMetrics

    private let amberColor = Color(red: 0.961, green: 0.620, blue: 0.043).opacity(0.85)

    var body: some View {
        let resolved = NotchPriorityResolver.resolve(
            calendarAlert: calendarService.activeAlertEvent,
            todoAlert: todoService.dueAlertItem,
            nowPlaying: nowPlayingService.prioritySummary
        )

        HStack(spacing: 0) {
            leftWing(for: resolved)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, metrics.isFloatingPill ? 12 : 14)

            if !metrics.isFloatingPill {
                Spacer()
                    .frame(width: metrics.notchWidth)
            }

            rightWing(for: resolved)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, metrics.isFloatingPill ? 12 : 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func leftWing(for content: WingContent) -> some View {
        switch content {
        case .calendarAlert(let event):
            HStack(spacing: 6) {
                Circle()
                    .fill(event.color)
                    .frame(width: 6, height: 6)
                Text(event.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        case .todoAlert(let todo):
            HStack(spacing: 6) {
                Circle()
                    .fill(amberColor)
                    .frame(width: 6, height: 6)
                Text(todo.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        case .nowPlaying(let summary):
            HStack(spacing: 6) {
                smallAlbumArt(data: nowPlayingService.activeTrack?.artworkData)
                Text(summary.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        case .none:
            Text("Ledge")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    @ViewBuilder
    private func rightWing(for content: WingContent) -> some View {
        switch content {
        case .calendarAlert(let event):
            Text(AlertScheduler.formattedCountdown(to: event.startDate, now: calendarService.now))
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.90))
        case .todoAlert(let todo):
            Text(todo.wingBadge(now: calendarService.now))
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(amberColor)
        case .nowPlaying:
            EqualizerBarsView()
        case .none:
            Text("—")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.55))
        }
    }

    @ViewBuilder
    private func smallAlbumArt(data: Data?) -> some View {
        if let data, let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 14, height: 14)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color.white.opacity(0.12))
                .frame(width: 14, height: 14)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.70))
                )
        }
    }
}

/// Subtle 3-bar equalizer indicator for active Now Playing wings.
private struct EqualizerBarsView: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            Capsule()
                .fill(Color.white.opacity(0.85))
                .frame(width: 2, height: 6)
            Capsule()
                .fill(Color.white.opacity(0.85))
                .frame(width: 2, height: 11)
            Capsule()
                .fill(Color.white.opacity(0.85))
                .frame(width: 2, height: 8)
        }
        .frame(height: 12)
    }
}
