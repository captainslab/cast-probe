import UIKit
import AVKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: ws)
        window.rootViewController = PhoneViewController()
        self.window = window
        window.makeKeyAndVisible()
    }
}

@MainActor final class PhoneViewController: UIViewController {
    private let core = PlayerCore.shared
    private let urlField = UITextField()
    private let reportView = UITextView()
    private let video = AVPlayerViewController()
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let title = UILabel(); title.text = "Cast Probe"; title.font = .preferredFont(forTextStyle: .largeTitle); title.adjustsFontForContentSizeCategory = true
        let description = UILabel(); description.text = "Test an HTTPS video on your iPhone or a supported display while parked."; description.numberOfLines = 0
        urlField.placeholder = "HTTPS media URL"; urlField.text = PlayerCore.sample.absoluteString; urlField.borderStyle = .roundedRect; urlField.keyboardType = .URL; urlField.autocapitalizationType = .none; urlField.autocorrectionType = .no
        let play = UIButton(type: .system); play.setTitle("Play URL", for: .normal); play.addTarget(self, action: #selector(playURL), for: .touchUpInside)
        let sample = UIButton(type: .system); sample.setTitle("Use test video", for: .normal); sample.addTarget(self, action: #selector(playSample), for: .touchUpInside)
        let share = UIButton(type: .system); share.setTitle("Share diagnostics", for: .normal); share.addTarget(self, action: #selector(shareReport), for: .touchUpInside)
        let route = AVRoutePickerView(); route.prioritizesVideoDevices = true; route.accessibilityLabel = "Choose AirPlay output"
        route.widthAnchor.constraint(equalToConstant: 44).isActive = true; route.heightAnchor.constraint(equalToConstant: 44).isActive = true
        let controls = UIStackView(arrangedSubviews: [play, route, sample]); controls.axis = .horizontal; controls.distribution = .equalSpacing
        addChild(video); video.player = core.player; video.view.heightAnchor.constraint(equalToConstant: 200).isActive = true
        reportView.isEditable = false; reportView.font = .monospacedSystemFont(ofSize: 12, weight: .regular); reportView.text = core.report
        let stack = UIStackView(arrangedSubviews: [title, description, urlField, controls, video.view, share, reportView]); stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack); video.didMove(toParent: self)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 18), stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -18), stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16), stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)])
        core.onChange = { [weak self] in self?.reportView.text = PlayerCore.shared.report }
    }
    @objc private func playURL() {
        view.endEditing(true)
        guard let text = urlField.text?.trimmingCharacters(in: .whitespacesAndNewlines), let url = URL(string: text), url.scheme?.lowercased() == "https", url.host != nil else { core.log("invalidHTTPSURL"); return }
        core.play(url, title: "Personal video")
    }
    @objc private func playSample() { urlField.text = PlayerCore.sample.absoluteString; view.endEditing(true); core.play(PlayerCore.sample, title: "Test video") }
    @objc private func shareReport() {
        let activity = UIActivityViewController(activityItems: [core.report], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = view; activity.popoverPresentationController?.sourceRect = view.bounds
        present(activity, animated: true)
    }
}
