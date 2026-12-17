import AVFoundation
import MediaPlayer
import Foundation
import os

@MainActor final class PlayerCore {
    static let shared = PlayerCore()
    static let sample = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!
    let player = AVPlayer()
    private let logger = Logger(subsystem: "io.captainlabs.castprobe", category: "Playback")
    private var lines: [String] = []
    private var observations: [NSKeyValueObservation] = []
    private var itemObservation: NSKeyValueObservation?
    var onChange: (() -> Void)?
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
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { _ in
            DispatchQueue.main.async { PlayerCore.shared.resume() }
            return .success
        }
        commands.pauseCommand.addTarget { _ in
            DispatchQueue.main.async { PlayerCore.shared.pause() }
            return .success
        }
    }
    func log(_ event: String) {
        logger.notice("\(event, privacy: .public)")
        lines.append("\(ISO8601DateFormatter().string(from: Date())) \(event)")
        if lines.count > 150 { lines.removeFirst(lines.count - 150) }
        onChange?()
    }
    var report: String { lines.joined(separator: "\n") }
    private func recordRoute() { log("externalPlaybackActive=\(player.isExternalPlaybackActive)") }
    private func recordStatus() { log("playerStatus=\(player.timeControlStatus.rawValue)") }
    func play(_ url: URL, title: String) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { log("audioSessionSetupFailed"); return }
        let item = AVPlayerItem(url: url)
        itemObservation = item.observe(\.status, options: [.new]) { _, _ in
            DispatchQueue.main.async {
                let core = PlayerCore.shared
                core.log("itemStatus=\(core.player.currentItem?.status.rawValue ?? -1)")
            }
        }
        player.replaceCurrentItem(with: item)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [MPMediaItemPropertyTitle: title, MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue, MPNowPlayingInfoPropertyPlaybackRate: 1.0]
        log("playRequested")
        player.play()
    }
    func resume() { guard player.currentItem != nil else { return }; player.play(); updateRate(1) }
    func pause() { player.pause(); updateRate(0) }
    private func updateRate(_ value: Double) {
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyPlaybackRate] = value
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
