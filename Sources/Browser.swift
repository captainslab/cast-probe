import UIKit
import WebKit
import AVKit

/// Phone-only browser. CarPlay uses the system's native touch interface.
@MainActor final class BrowserViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, UITextFieldDelegate {
    private let address = UITextField()
    private let feedback = UILabel()
    private lazy var web: WKWebView = {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        // Keep standard user gestures and content-provider playback rules.
        let result = WKWebView(frame: .zero, configuration: config)
        result.navigationDelegate = self
        result.uiDelegate = self
        result.accessibilityIdentifier = "webBrowser"
        return result
    }()
    private var smoke = false
    private var smokeProbes = 0
    private var smokeStartTime: Double?
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Browser"
        view.backgroundColor = .systemBackground
        address.placeholder = "HTTPS website"
        address.borderStyle = .roundedRect
        address.keyboardType = .URL
        address.returnKeyType = .go
        address.autocapitalizationType = .none
        address.autocorrectionType = .no
        address.accessibilityIdentifier = "browserAddress"
        address.delegate = self
        address.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        let go = actionButton("Go", icon: "arrow.right") { [weak self] in self?.loadAddress() }
        let first = UIStackView(arrangedSubviews: [address, go])
        first.spacing = 8
        go.setContentHuggingPriority(.required, for: .horizontal)
        let back = actionButton("", icon: "chevron.left") { [weak self] in self?.web.goBack() }
        back.accessibilityLabel = "Back"
        let forward = actionButton("", icon: "chevron.right") { [weak self] in self?.web.goForward() }
        forward.accessibilityLabel = "Forward"
        let youtube = actionButton("YouTube", icon: "play.rectangle") { [weak self] in self?.navigate("https://m.youtube.com/") }
        youtube.accessibilityIdentifier = "openYouTube"
        let route = AVRoutePickerView()
        route.prioritizesVideoDevices = true
        route.accessibilityLabel = "Choose AirPlay output"
        route.widthAnchor.constraint(equalToConstant: 46).isActive = true
        let toolbar = UIStackView(arrangedSubviews: [back, forward, youtube, route])
        toolbar.spacing = 6
        toolbar.distribution = .fillProportionally
        let save = actionButton("Save direct video link", icon: "plus.rectangle.on.rectangle") { [weak self] in self?.saveDirectLink() }
        save.accessibilityIdentifier = "saveDirectVideo"
        feedback.text = "Play web video on the phone. Use its AirPlay control if supported."
        feedback.textColor = .secondaryLabel
        feedback.font = .preferredFont(forTextStyle: .caption1)
        feedback.numberOfLines = 0
        feedback.accessibilityIdentifier = "browserStatus"
        let stack = UIStackView(arrangedSubviews: [first, toolbar, save, feedback, web])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 8
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
        web.setContentHuggingPriority(.defaultLow, for: .vertical)
        web.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { loadAddress(); return true }
    private func loadAddress() {
        view.endEditing(true)
        navigate(address.text ?? "")
    }
    private func navigate(_ text: String) {
        loadViewIfNeeded()
        guard let url = MediaLibrary.validRemoteURL(text) else { feedback.text = "Enter a valid HTTPS website."; return }
        address.text = url.absoluteString
        feedback.text = "Loading…"
        web.load(URLRequest(url: url))
    }
    private func saveDirectLink() {
        let value = web.url?.absoluteString ?? address.text ?? ""
        guard let url = MediaLibrary.validRemoteURL(value),
              ["mp4", "m4v", "mov", "m3u8"].contains(url.pathExtension.lowercased()) else {
            feedback.text = "This is a webpage. Save a direct MP4, MOV, M4V or HLS link instead."
            return
        }
        do {
            _ = try MediaLibrary.shared.addRemote(value)
            feedback.text = "Saved. Select the video in Library or on a supported CarPlay display."
        } catch { feedback.text = error.localizedDescription }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url,
              ["https", "about", "blob"].contains(url.scheme?.lowercased() ?? "") else { decisionHandler(.cancel); return }
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
            decisionHandler(.cancel)
        } else { decisionHandler(.allow) }
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        address.text = webView.url?.absoluteString
        feedback.text = "Ready. Web video uses its own playback and route controls."
        if smoke { inspectSmoke() }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        feedback.text = "Page could not load. Check the connection and try again."
        if smoke { writeSmoke(["state": "navigation_error", "code": String((error as NSError).code)]) }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if smoke { writeSmoke(["state": "navigation_error", "code": String((error as NSError).code)]) }
    }
    func startSmoke() {
        smoke = true
        smokeProbes = 0
        smokeStartTime = nil
        navigate("https://m.youtube.com/watch?v=jNQXAC9IVRw")
    }
    private func inspectSmoke() {
        smokeProbes += 1
        web.evaluateJavaScript("JSON.stringify({title:document.title,ready:document.readyState,video:!!document.querySelector('video'),videoReady:document.querySelector('video')?.readyState??0,paused:document.querySelector('video')?.paused??true,time:document.querySelector('video')?.currentTime??0})") { [weak self] value, error in
            guard let self else { return }
            let result = (value as? String) ?? ""
            let host = self.web.url?.host ?? ""
            let data = result.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let video = data["video"] as? Bool ?? false
            let paused = data["paused"] as? Bool ?? true
            let time = data["time"] as? Double ?? 0
            if !paused && self.smokeStartTime == nil { self.smokeStartTime = time }
            let advanced = !paused && time - (self.smokeStartTime ?? time) >= 1
            let status = advanced ? "playback_verified" : (video ? "video_element_detected" : "page_loaded")
            self.writeSmoke(["state": error == nil ? status : "probe_error", "host": host, "probe": result, "videoElement": String(video), "playbackTest": advanced ? "verified" : "not_verified"])
            self.feedback.text = advanced ? "YouTube playback verified" : (video ? "YouTube video detected; tap Play" : "YouTube page loaded; waiting for video")
            if !advanced && self.smokeProbes < 30 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.inspectSmoke() }
            }
        }
    }
    private func writeSmoke(_ result: [String: String]) {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: root.appendingPathComponent("browser-smoke.json"), options: .atomic)
        }
    }
}
