import AppKit
import Foundation
import Observation

enum PlaybackState: Equatable, Sendable {
    case stopped
    case paused
    case playing
}

enum MediaPlayerApp: String, CaseIterable, Equatable, Sendable {
    case appleMusic = "com.apple.Music"
    case spotify = "com.spotify.client"

    var appName: String {
        switch self {
        case .appleMusic: return "Music"
        case .spotify: return "Spotify"
        }
    }
}

struct NowPlayingTrack: Equatable, Sendable {
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let position: TimeInterval
    let artworkData: Data?
    let source: MediaPlayerApp

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, position / duration))
    }
}

@MainActor
protocol NowPlayingProvider: AnyObject {
    var playbackState: PlaybackState { get }
    var activeTrack: NowPlayingTrack? { get }
    func start()
    func teardown()
    func togglePlayPause()
    func nextTrack()
}

/// Pure parser for `NSDistributedNotificationCenter` payloads from Apple Music and Spotify.
struct NowPlayingPayloadParser: Sendable {
    static let appleMusicNotification = "com.apple.Music.playerInfo"
    static let spotifyNotification = "com.spotify.client.PlaybackStateChanged"

    static func parse(
        notificationName: String,
        userInfo: [AnyHashable: Any]?
    ) -> (state: PlaybackState, track: NowPlayingTrack?)? {
        let source: MediaPlayerApp
        switch notificationName {
        case appleMusicNotification:
            source = .appleMusic
        case spotifyNotification:
            source = .spotify
        default:
            return nil
        }

        let rawState = (userInfo?["Player State"] as? String ?? "").lowercased()
        let state: PlaybackState
        switch rawState {
        case "playing":
            state = .playing
        case "paused":
            state = .paused
        default:
            state = .stopped
        }

        // Strict conditional visibility rule: never expose track data when not playing.
        guard state == .playing else {
            return (state, nil)
        }

        let title = (userInfo?["Name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let artist = (userInfo?["Artist"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let album = (userInfo?["Album"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !title.isEmpty else {
            return (.playing, nil)
        }

        var duration: TimeInterval = 0
        if let totalMs = userInfo?["Total Time"] as? Double {
            duration = totalMs / 1000.0
        } else if let totalMs = userInfo?["Total Time"] as? Int {
            duration = Double(totalMs) / 1000.0
        } else if let spotifyDuration = userInfo?["Duration"] as? Double {
            duration = spotifyDuration > 1000 ? spotifyDuration / 1000.0 : spotifyDuration
        }

        let track = NowPlayingTrack(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: 0,
            artworkData: nil,
            source: source
        )
        return (.playing, track)
    }
}

/// Tracks active playback from already-running Apple Music or Spotify instances using
/// `NSDistributedNotificationCenter` and off-main-actor `osascript` / `NSAppleScript` queries.
/// Never uses private `MediaRemote.framework` and never launches a closed media player.
@Observable
@MainActor
final class NowPlayingService: NowPlayingProvider {
    private(set) var playbackState: PlaybackState = .stopped
    private(set) var activeTrack: NowPlayingTrack?

    var prioritySummary: NowPlayingSummary? {
        guard playbackState == .playing, let track = activeTrack else {
            return nil
        }
        return NowPlayingSummary(title: track.title, artist: track.artist)
    }

    var onStateChanged: ((NowPlayingTrack?) -> Void)?

    private var musicObserver: NSObjectProtocol?
    private var spotifyObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var progressTickTask: Task<Void, Never>?
    private var artworkCache: [String: Data] = [:]

    func start() {
        installNotificationObservers()
        pollAlreadyRunningPlayers()
    }

    func teardown() {
        if let musicObserver {
            DistributedNotificationCenter.default().removeObserver(musicObserver)
            self.musicObserver = nil
        }
        if let spotifyObserver {
            DistributedNotificationCenter.default().removeObserver(spotifyObserver)
            self.spotifyObserver = nil
        }
        if let terminateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(terminateObserver)
            self.terminateObserver = nil
        }
        progressTickTask?.cancel()
        progressTickTask = nil
    }

    func togglePlayPause() {
        guard let source = activeTrack?.source else { return }
        guard isAppRunning(source) else {
            clearPlayback()
            return
        }
        let appName = source.appName
        Task.detached(priority: .userInitiated) { [weak self] in
            _ = Self.runOsascript("tell application \"\(appName)\" to playpause")
            await MainActor.run { [weak self] in
                self?.refreshFromRunningPlayer(source)
            }
        }
    }

    func nextTrack() {
        guard let source = activeTrack?.source else { return }
        guard isAppRunning(source) else {
            clearPlayback()
            return
        }
        let appName = source.appName
        Task.detached(priority: .userInitiated) { [weak self] in
            _ = Self.runOsascript("tell application \"\(appName)\" to next track")
            try? await Task.sleep(for: .milliseconds(200))
            await MainActor.run { [weak self] in
                self?.refreshFromRunningPlayer(source)
            }
        }
    }

    private func installNotificationObservers() {
        let center = DistributedNotificationCenter.default()

        if musicObserver == nil {
            musicObserver = center.addObserver(
                forName: NSNotification.Name(NowPlayingPayloadParser.appleMusicNotification),
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let userInfo = notification.userInfo
                let name = notification.name.rawValue
                Task { @MainActor [weak self] in
                    self?.handleDistributedNotification(name: name, userInfo: userInfo)
                }
            }
        }

        if spotifyObserver == nil {
            spotifyObserver = center.addObserver(
                forName: NSNotification.Name(NowPlayingPayloadParser.spotifyNotification),
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let userInfo = notification.userInfo
                let name = notification.name.rawValue
                Task { @MainActor [weak self] in
                    self?.handleDistributedNotification(name: name, userInfo: userInfo)
                }
            }
        }

        if terminateObserver == nil {
            terminateObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let bundleID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                    .bundleIdentifier
                Task { @MainActor [weak self] in
                    guard let self, let bundleID,
                          let activeSource = self.activeTrack?.source,
                          activeSource.rawValue == bundleID else { return }
                    self.clearPlayback()
                }
            }
        }
    }

    private func handleDistributedNotification(name: String, userInfo: [AnyHashable: Any]?) {
        guard let parsed = NowPlayingPayloadParser.parse(notificationName: name, userInfo: userInfo) else {
            return
        }

        if parsed.state != .playing {
            clearPlayback()
            return
        }

        if let track = parsed.track {
            let cacheKey = "\(track.source.rawValue)-\(track.title)-\(track.artist)"
            let cachedArtwork = artworkCache[cacheKey]
            let updated = NowPlayingTrack(
                title: track.title,
                artist: track.artist,
                album: track.album,
                duration: track.duration,
                position: track.position,
                artworkData: cachedArtwork,
                source: track.source
            )
            applyPlayingTrack(updated)
            refreshFromRunningPlayer(track.source)
        }
    }

    private func pollAlreadyRunningPlayers() {
        for app in MediaPlayerApp.allCases where isAppRunning(app) {
            refreshFromRunningPlayer(app)
        }
    }

    private func refreshFromRunningPlayer(_ app: MediaPlayerApp) {
        guard isAppRunning(app) else {
            if activeTrack?.source == app {
                clearPlayback()
            }
            return
        }

        Task.detached(priority: .utility) { [weak self] in
            let metadata = Self.fetchMetadata(for: app)
            await MainActor.run { [weak self] in
                guard let self else { return }
                guard let metadata else {
                    if self.activeTrack?.source == app {
                        self.clearPlayback()
                    }
                    return
                }

                let cacheKey = "\(app.rawValue)-\(metadata.title)-\(metadata.artist)"
                if let art = metadata.artworkData {
                    self.artworkCache[cacheKey] = art
                }
                let resolvedArt = metadata.artworkData ?? self.artworkCache[cacheKey]

                let track = NowPlayingTrack(
                    title: metadata.title,
                    artist: metadata.artist,
                    album: metadata.album,
                    duration: metadata.duration,
                    position: metadata.position,
                    artworkData: resolvedArt,
                    source: app
                )
                self.applyPlayingTrack(track)
            }
        }
    }

    private func applyPlayingTrack(_ track: NowPlayingTrack) {
        let wasPlaying = (playbackState == .playing && activeTrack != nil)
        playbackState = .playing
        activeTrack = track
        startProgressTickIfNeeded()
        if !wasPlaying {
            onStateChanged?(track)
        }
    }

    private func clearPlayback() {
        let wasPlaying = (playbackState == .playing && activeTrack != nil)
        playbackState = .stopped
        activeTrack = nil
        progressTickTask?.cancel()
        progressTickTask = nil
        if wasPlaying {
            onStateChanged?(nil)
        }
    }

    private func startProgressTickIfNeeded() {
        guard progressTickTask == nil else { return }
        progressTickTask = Task { [weak self] in
            var tickCount = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self,
                      self.playbackState == .playing,
                      let current = self.activeTrack else {
                    break
                }

                let nextPos = min(current.duration, current.position + 1)
                self.activeTrack = NowPlayingTrack(
                    title: current.title,
                    artist: current.artist,
                    album: current.album,
                    duration: current.duration,
                    position: nextPos,
                    artworkData: current.artworkData,
                    source: current.source
                )

                tickCount += 1
                if tickCount % 5 == 0 {
                    self.refreshFromRunningPlayer(current.source)
                }
            }
        }
    }

    private func isAppRunning(_ app: MediaPlayerApp) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: app.rawValue).isEmpty
    }

    // MARK: - Off-Main-Actor AppleScript Queries

    private nonisolated static func fetchMetadata(for app: MediaPlayerApp) -> NowPlayingTrack? {
        let script: String
        switch app {
        case .appleMusic:
            script = """
            tell application "Music"
                if player state is playing then
                    set tName to name of current track
                    set tArtist to artist of current track
                    set tAlbum to album of current track
                    set tDur to duration of current track
                    set tPos to player position
                    return tName & "|||" & tArtist & "|||" & tAlbum & "|||" & tDur & "|||" & tPos
                else
                    return "NOT_PLAYING"
                end if
            end tell
            """
        case .spotify:
            script = """
            tell application "Spotify"
                if player state is playing then
                    set tName to name of current track
                    set tArtist to artist of current track
                    set tAlbum to album of current track
                    set tDur to (duration of current track) / 1000
                    set tPos to player position
                    set tArt to artwork url of current track
                    return tName & "|||" & tArtist & "|||" & tAlbum & "|||" & tDur & "|||" & tPos & "|||" & tArt
                else
                    return "NOT_PLAYING"
                end if
            end tell
            """
        }

        guard let output = runOsascript(script), output != "NOT_PLAYING" else {
            return nil
        }

        let parts = output.components(separatedBy: "|||")
        guard parts.count >= 5 else { return nil }

        let title = parts[0]
        let artist = parts[1]
        let album = parts[2]
        let duration = Double(parts[3]) ?? 0
        let position = Double(parts[4]) ?? 0

        var artworkData: Data?
        if app == .spotify, parts.count >= 6, let url = URL(string: parts[5]) {
            artworkData = try? Data(contentsOf: url)
        } else if app == .appleMusic {
            artworkData = fetchAppleMusicArtwork()
        }

        return NowPlayingTrack(
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            position: position,
            artworkData: artworkData,
            source: app
        )
    }

    private nonisolated static func fetchAppleMusicArtwork() -> Data? {
        let script = NSAppleScript(source: """
        tell application "Music"
            if (count of artworks of current track) > 0 then
                return raw data of artwork 1 of current track
            end if
        end tell
        """)
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)
        return result?.data
    }

    private nonisolated static func runOsascript(_ source: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }
}
