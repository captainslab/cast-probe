#if CARPLAY_VIDEO
import UIKit
import CarPlay
import CoreMedia

@MainActor final class CarSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate, CPSessionConfigurationDelegate {
    private var configuration: CPSessionConfiguration?
    private var root: CPListTemplate?
    private let library = MediaLibrary.shared
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        let configuration = CPSessionConfiguration(delegate: self)
        self.configuration = configuration
        let supported = configuration.supportsVideoPlayback
        PlayerCore.shared.setCarStatus(supported ? "Video-capable session" : "Video unsupported")
        PlayerCore.shared.log("carSceneConnected supportsVideoPlayback=\(supported)")
        let root = CPListTemplate(title: "Captain Cast", sections: sections())
        self.root = root
        interfaceController.setRootTemplate(root, animated: false) { success, _ in PlayerCore.shared.log("rootTemplateInstalled=\(success)") }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: MediaLibrary.changed, object: nil)
    }
    private func sections() -> [CPListSection] {
        let supported = configuration?.supportsVideoPlayback == true
        guard supported else {
            let item = CPListItem(text: "Video unavailable", detailText: "This CarPlay session does not support native video")
            item.isEnabled = false
            return [CPListSection(items: [item])]
        }
        let rows = library.entries.prefix(20).map { entry -> CPListItem in
            let detail = entry.kind == .file ? "Saved file" : "Video stream"
            let item = CPListItem(text: entry.title, detailText: detail)
            item.isEnabled = library.url(for: entry) != nil
            item.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .zero, duration: .zero)
            item.handler = { [weak self] _, completion in
                defer { completion() }
                guard self?.configuration?.supportsVideoPlayback == true else { PlayerCore.shared.log("unsupportedVideoSelection"); return }
                PlayerCore.shared.play(entry)
            }
            return item
        }
        return [CPListSection(items: rows)]
    }
    @objc private func refresh() { root?.updateSections(sections()) }
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        NotificationCenter.default.removeObserver(self, name: MediaLibrary.changed, object: nil)
        root = nil
        configuration = nil
        PlayerCore.shared.pause()
        PlayerCore.shared.setCarStatus("Not connected")
        PlayerCore.shared.log("carSceneDisconnected")
    }
    func sessionConfiguration(_ sessionConfiguration: CPSessionConfiguration, limitedUserInterfacesChanged limitedUserInterfaces: CPLimitableUserInterface) {
        PlayerCore.shared.log("carInterfaceLimitsChanged=\(limitedUserInterfaces.rawValue)")
    }
}
#endif
