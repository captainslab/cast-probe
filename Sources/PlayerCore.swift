import AVFoundation
import MediaPlayer
import Foundation
import os

@MainActor final class PlayerCore {
    static let shared = PlayerCore()
    static let changed = Notification.Name("CaptainCastPlayerChanged")
    let player = AVPlayer()
    private let logger = Logger(subsystem: "io.captainlabs.castprobe", category: "Playback")
    private var lines: [String] = []
    private var observations: [NSKeyValueObservation] = []
    private var itemObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var currentTitle = ""
    private var message = "Ready"
    private(set) var carStatus = "Not connected"
    private init() {
        player.allowsExternalPlayback = true
        observations = [
            player.observe(\.isExternalPlaybackActive, options: [.initial, .new]) { _, _ in
                DispatchQueue.main.async { PlayerCore.shared.recordRoute() }
            },
            player.observe(\.timeControlStatus, options: [.new]) { _, _ in
                DispatchQueue.main.async { PlayerCore.shared.recordStatus() }
            }
        ]
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main) { _ in
            DispatchQueue.main.async { PlayerCore.shared.updateNowPlaying() }
        }
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { _ in DispatchQueue.main.async { PlayerCore.shared.resume() }; return .success }
        commands.pauseCommand.addTarget { _ in DispatchQueue.main.async { PlayerCore.shared.pause() }; return .success }
        commands.togglePlayPauseCommand.addTarget { _ in
            DispatchQueue.main.async {
                let c = PlayerCore.shared
                if c.player.rate == 0 { c.resume() } else { c.pause() }
            }
            return .success
        }
        commands.changePlaybackPositionCommand.addTarget { event in
            guard let position = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = position.positionTime
            DispatchQueue.main.async { PlayerCore.shared.seek(seconds) }
            return .success
        }
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { event in
            DispatchQueue.main.async {
                let c = PlayerCore.shared
                guard let item = event.object as? AVPlayerItem, item === c.player.currentItem else { return }
                c.message = "Playback ended"
                c.updateNowPlaying()
                c.log("playbackEnded")
            }
        }
    }
    var statusText: String {
        let playback = currentTitle.isEmpty ? message : "\(currentTitle) · \(message)"
        let route = player.isExternalPlaybackActive ? "External video output active" : "Phone playback"
        return "\(playback)\n\(route) · CarPlay: \(carStatus)"
    }
    func setCarStatus(_ value: String) { carStatus = value; log("carStatus=\(value)") }
    func log(_ event: String) {
        logger.notice("\(event, privacy: .public)")
        lines.append("\(ISO8601DateFormatter().string(from: Date())) \(event)")
        if lines.count > 150 { lines.removeFirst(lines.count - 150) }
        NotificationCenter.default.post(name: Self.changed, object: self)
    }
    var report: String { lines.joined(separator: "\n") }
    private func recordRoute() { log("externalPlaybackActive=\(player.isExternalPlaybackActive)") }
    private func recordStatus() {
        switch player.timeControlStatus {
        case .playing: message = "Playing"
        case .waitingToPlayAtSpecifiedRate: message = "Buffering"
        case .paused:
            if player.currentItem?.status != .failed { message = player.currentItem == nil ? "Ready" : "Paused" }
        @unknown default: message = "Unknown"
        }
        if player.currentItem?.status == .failed { message = "Playback failed" }
        updateNowPlaying()
        log("playerStatus=\(player.timeControlStatus.rawValue)")
    }
    func play(_ entry: MediaEntry) {
        guard let url = MediaLibrary.shared.url(for: entry) else { message = "Video is missing"; log("missingMedia"); return }
        play(url, title: entry.title)
    }
    private func play(_ url: URL, title: String) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { message = "Audio session unavailable"; log("audioSessionSetupFailed"); return }
        let item = AVPlayerItem(url: url)
        itemObservation = item.observe(\.status, options: [.new]) { _, _ in
            DispatchQueue.main.async {
                let core = PlayerCore.shared
                if core.player.currentItem?.status == .failed {
                    core.message = "Playback failed. Check the video link or file."
                    core.log("itemFailed")
                } else { core.log("itemStatus=\(core.player.currentItem?.status.rawValue ?? -1)") }
            }
        }
        currentTitle = title
        message = "Loading"
        player.replaceCurrentItem(with: item)
        updateNowPlaying()
        log("playRequested")
        player.play()
    }
    func resume() {
        guard player.currentItem != nil else { return }
        if let item = player.currentItem, item.duration.seconds.isFinite, player.currentTime().seconds >= item.duration.seconds { player.seek(to: .zero) }
        player.play()
        updateNowPlaying()
    }
    func pause() { player.pause(); updateNowPlaying() }
    func seek(_ seconds: Double) {
        guard seconds.isFinite, seconds >= 0, player.currentItem != nil else { return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }
    private func updateNowPlaying() {
        guard player.currentItem != nil else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentTitle,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyPlaybackRate: player.rate
        ]
        let elapsed = player.currentTime().seconds
        if elapsed.isFinite { info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed }
        if let duration = player.currentItem?.duration.seconds, duration.isFinite { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
    func writePlaybackSmoke() {
        let current = player.currentTime().seconds
        let data: [String: Any] = ["itemStatus": player.currentItem?.status.rawValue ?? -1, "timeControlStatus": player.timeControlStatus.rawValue, "currentTime": current.isFinite ? current : -1, "rate": player.rate]
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let bytes = try? JSONSerialization.data(withJSONObject: data, options: [.sortedKeys, .prettyPrinted]) { try? bytes.write(to: root.appendingPathComponent("playback-smoke.json"), options: .atomic) }
    }
}
