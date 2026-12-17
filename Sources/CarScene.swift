#if CARPLAY_VIDEO
import UIKit
import CarPlay
import CoreMedia

@MainActor final class CarSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate, CPSessionConfigurationDelegate {
    private var configuration: CPSessionConfiguration?
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        let configuration = CPSessionConfiguration(delegate: self)
        self.configuration = configuration
        let supported = configuration.supportsVideoPlayback
        PlayerCore.shared.log("carSceneConnected supportsVideoPlayback=\(supported)")
        let item = CPListItem(text: supported ? "Play test video" : "Video unavailable", detailText: supported ? "Use the system video player" : "This CarPlay session does not support native video")
        item.isEnabled = supported
        if supported {
            item.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .zero, duration: .zero)
            item.handler = { [weak self] _, completion in
                defer { completion() }
                guard self?.configuration?.supportsVideoPlayback == true else { PlayerCore.shared.log("unsupportedVideoSelection"); return }
                PlayerCore.shared.play(PlayerCore.sample, title: "CarPlay test video")
            }
        }
        let root = CPListTemplate(title: "Cast Probe", sections: [CPListSection(items: [item])])
        interfaceController.setRootTemplate(root, animated: false) { success, _ in PlayerCore.shared.log("rootTemplateInstalled=\(success)") }
    }
    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        configuration = nil
        PlayerCore.shared.pause()
        PlayerCore.shared.log("carSceneDisconnected")
    }
    func sessionConfiguration(_ sessionConfiguration: CPSessionConfiguration, limitedUserInterfacesChanged limitedUserInterfaces: CPLimitableUserInterface) {
        PlayerCore.shared.log("carInterfaceLimitsChanged=\(limitedUserInterfaces.rawValue)")
    }
}
#endif
