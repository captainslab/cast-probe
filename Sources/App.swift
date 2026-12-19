import UIKit
import AVKit
import UniformTypeIdentifiers

@main final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: ws)
        let tabs = UITabBarController()
        let library = UINavigationController(rootViewController: PhoneViewController())
        library.tabBarItem = UITabBarItem(title: "Library", image: UIImage(systemName: "play.rectangle.on.rectangle"), tag: 0)
        let browser = UINavigationController(rootViewController: BrowserViewController())
        browser.tabBarItem = UITabBarItem(title: "Browser", image: UIImage(systemName: "globe"), tag: 1)
        let diagnostics = UINavigationController(rootViewController: DiagnosticsViewController())
        diagnostics.tabBarItem = UITabBarItem(title: "Status", image: UIImage(systemName: "waveform.path.ecg"), tag: 2)
        tabs.viewControllers = [library, browser, diagnostics]
        tabs.view.tintColor = .systemBlue
        window.rootViewController = tabs
        self.window = window
        window.makeKeyAndVisible()
        if ProcessInfo.processInfo.arguments.contains("--playback-smoke") {
            PlayerCore.shared.play(MediaLibrary.sample)
            DispatchQueue.main.asyncAfter(deadline: .now() + 18) { PlayerCore.shared.writePlaybackSmoke() }
        }
        if ProcessInfo.processInfo.arguments.contains("--browser-smoke") {
            tabs.selectedIndex = 1
            (browser.topViewController as? BrowserViewController)?.startSmoke()
        }
    }
}

@MainActor func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> UIButton {
    var config = UIButton.Configuration.tinted()
    config.title = title
    config.image = UIImage(systemName: icon)
    config.imagePadding = 6
    config.cornerStyle = .medium
    config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
    let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
    button.titleLabel?.adjustsFontForContentSizeCategory = true
    return button
}

@MainActor final class PhoneViewController: UIViewController, UIDocumentPickerDelegate, UITextFieldDelegate {
    private let core = PlayerCore.shared
    private let library = MediaLibrary.shared
    private let urlField = UITextField()
    private let list = UIStackView()
    private let status = UILabel()
    private let video = AVPlayerViewController()
    private var videoHeight: NSLayoutConstraint?
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Captain Cast"
        view.backgroundColor = .systemBackground
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.keyboardDismissMode = .interactive
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(stack)
        let width = stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32)
        width.priority = .defaultHigh
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            stack.centerXAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
            width, stack.widthAnchor.constraint(lessThanOrEqualToConstant: 760)
        ])
        addChild(video)
        video.player = core.player
        video.view.backgroundColor = .black
        video.view.layer.cornerRadius = 14
        video.view.clipsToBounds = true
        video.view.accessibilityIdentifier = "nativePlayer"
        stack.addArrangedSubview(video.view)
        video.didMove(toParent: self)
        let height = video.view.heightAnchor.constraint(equalToConstant: 210)
        height.isActive = true
        videoHeight = height
        status.font = .preferredFont(forTextStyle: .subheadline)
        status.adjustsFontForContentSizeCategory = true
        status.numberOfLines = 0
        status.textColor = .secondaryLabel
        status.accessibilityIdentifier = "playbackStatus"
        stack.addArrangedSubview(status)
        let route = AVRoutePickerView()
        route.prioritizesVideoDevices = true
        route.accessibilityLabel = "Choose AirPlay output"
        route.widthAnchor.constraint(equalToConstant: 50).isActive = true
        route.heightAnchor.constraint(equalToConstant: 48).isActive = true
        let stop = actionButton("Pause", icon: "pause.fill") { [weak self] in self?.core.pause() }
        let resume = actionButton("Resume", icon: "play.fill") { [weak self] in self?.core.resume() }
        let controls = UIStackView(arrangedSubviews: [resume, stop, route])
        controls.distribution = .fillProportionally
        controls.spacing = 8
        stack.addArrangedSubview(controls)
        let heading = UILabel()
        heading.text = "Add a video"
        heading.font = .preferredFont(forTextStyle: .headline)
        stack.addArrangedSubview(heading)
        urlField.placeholder = "HTTPS video or HLS URL"
        urlField.accessibilityIdentifier = "mediaURL"
        urlField.borderStyle = .roundedRect
        urlField.keyboardType = .URL
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        urlField.returnKeyType = .go
        urlField.delegate = self
        urlField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        stack.addArrangedSubview(urlField)
        let save = actionButton("Add & play", icon: "plus.circle.fill") { [weak self] in self?.addURL() }
        save.accessibilityIdentifier = "addMedia"
        let importButton = actionButton("Import file", icon: "folder") { [weak self] in self?.importFile() }
        let add = UIStackView(arrangedSubviews: [save, importButton])
        add.spacing = 8
        add.distribution = .fillEqually
        stack.addArrangedSubview(add)
        let libraryTitle = UILabel()
        libraryTitle.text = "Saved videos"
        libraryTitle.font = .preferredFont(forTextStyle: .headline)
        stack.addArrangedSubview(libraryTitle)
        list.axis = .vertical
        list.spacing = 8
        stack.addArrangedSubview(list)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshLibrary), name: MediaLibrary.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshStatus), name: PlayerCore.changed, object: nil)
        refreshLibrary()
        refreshStatus()
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = max(1, min(view.safeAreaLayoutGuide.layoutFrame.width - 32, 760))
        let height = min(width * 9 / 16, max(150, view.safeAreaLayoutGuide.layoutFrame.height * 0.46))
        if let c = videoHeight, abs(c.constant - height) > 1 { c.constant = height }
    }
    @objc private func refreshStatus() {
        status.text = core.statusText
    }
    @objc private func refreshLibrary() {
        list.arrangedSubviews.forEach { list.removeArrangedSubview($0); $0.removeFromSuperview() }
        for entry in library.entries {
            let button = actionButton(entry.title, icon: entry.kind == .file ? "film" : "play.rectangle") { [weak self] in self?.core.play(entry) }
            button.contentHorizontalAlignment = .leading
            button.accessibilityIdentifier = entry.id == MediaLibrary.sample.id ? "sampleVideo" : "libraryVideo"
            let row = UIStackView(arrangedSubviews: [button])
            row.spacing = 8
            if entry.id != MediaLibrary.sample.id {
                let remove = actionButton("", icon: "trash") { [weak self] in self?.confirmRemove(entry) }
                remove.accessibilityLabel = "Remove \(entry.title)"
                remove.widthAnchor.constraint(equalToConstant: 48).isActive = true
                row.addArrangedSubview(remove)
            }
            list.addArrangedSubview(row)
        }
    }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { addURL(); return true }
    private func addURL() {
        view.endEditing(true)
        do {
            let entry = try library.addRemote(urlField.text ?? "")
            urlField.text = ""
            core.play(entry)
        } catch { showError(error.localizedDescription) }
    }
    private func importFile() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.movie], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do { core.play(try library.importMovie(url)) }
        catch { showError(error.localizedDescription) }
    }
    private func confirmRemove(_ entry: MediaEntry) {
        let alert = UIAlertController(title: "Remove video?", message: entry.title, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Remove", style: .destructive) { [weak self] _ in
            do { try self?.library.remove(entry) } catch { self?.showError(error.localizedDescription) }
        })
        present(alert, animated: true)
    }
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Captain Cast", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

@MainActor final class DiagnosticsViewController: UIViewController {
    private let report = UITextView()
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Connection status"
        view.backgroundColor = .systemBackground
        report.translatesAutoresizingMaskIntoConstraints = false
        report.isEditable = false
        report.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        report.accessibilityIdentifier = "connectionLog"
        view.addSubview(report)
        NSLayoutConstraint.activate([
            report.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            report.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            report.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            report.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .action, target: self, action: #selector(share))
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: PlayerCore.changed, object: nil)
        refresh()
    }
    @objc private func refresh() { report.text = PlayerCore.shared.statusText + "\n\n" + PlayerCore.shared.report }
    @objc private func share() {
        let activity = UIActivityViewController(activityItems: [report.text ?? ""], applicationActivities: nil)
        activity.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItem
        present(activity, animated: true)
    }
}
