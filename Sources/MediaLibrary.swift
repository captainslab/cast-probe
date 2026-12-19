import Foundation

struct MediaEntry: Codable, Equatable, Identifiable {
    enum Kind: String, Codable { case remote, file }
    let id: UUID
    let title: String
    let location: String
    let kind: Kind
}

final class MediaLibrary {
    static let changed = Notification.Name("CaptainCastLibraryChanged")
    static let sample = MediaEntry(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, title: "Test video", location: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8", kind: .remote)
    static let shared = MediaLibrary(directory: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("CaptainCast", isDirectory: true))
    private let directory: URL
    private let fm = FileManager.default
    private var saved: [MediaEntry] = []
    private var index: URL { directory.appendingPathComponent("library.json") }
    private var mediaDirectory: URL { directory.appendingPathComponent("Media", isDirectory: true) }
    var entries: [MediaEntry] { saved + [Self.sample] }
    enum LibraryError: LocalizedError {
        case invalidURL, invalidMovie, full, invalidEntry
        var errorDescription: String? {
            switch self {
            case .invalidURL: return "Enter a valid HTTPS media URL."
            case .invalidMovie: return "Choose an MP4, MOV or M4V video file."
            case .full: return "The library is full. Remove a video first."
            case .invalidEntry: return "This video is not in the library."
            }
        }
    }
    init(directory: URL) {
        self.directory = directory
        if let data = try? Data(contentsOf: index), let values = try? JSONDecoder().decode([MediaEntry].self, from: data) {
            saved = Array(values.filter { $0.id != Self.sample.id && url(for: $0) != nil }.prefix(100))
        }
    }
    static func validRemoteURL(_ value: String) -> URL? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = URLComponents(string: text), c.scheme?.lowercased() == "https", let host = c.host, !host.isEmpty, c.user == nil, c.password == nil else { return nil }
        return c.url
    }
    func url(for entry: MediaEntry) -> URL? {
        switch entry.kind {
        case .remote: return Self.validRemoteURL(entry.location)
        case .file:
            guard !entry.location.isEmpty, entry.location == (entry.location as NSString).lastPathComponent, entry.location != ".", entry.location != ".." else { return nil }
            let file = mediaDirectory.appendingPathComponent(entry.location)
            guard fm.fileExists(atPath: file.path), file.resolvingSymlinksInPath().deletingLastPathComponent().path == mediaDirectory.resolvingSymlinksInPath().path else { return nil }
            return file
        }
    }
    @discardableResult func addRemote(_ value: String, title: String? = nil) throws -> MediaEntry {
        guard let url = Self.validRemoteURL(value) else { throw LibraryError.invalidURL }
        if let existing = entries.first(where: { $0.kind == .remote && $0.location == url.absoluteString }) { return existing }
        guard saved.count < 100 else { throw LibraryError.full }
        let name = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let entry = MediaEntry(id: UUID(), title: String((name.isEmpty ? (url.lastPathComponent.isEmpty ? (url.host ?? "Stream") : url.lastPathComponent) : name).prefix(100)), location: url.absoluteString, kind: .remote)
        try persist([entry] + saved)
        return entry
    }
    func importMovie(_ source: URL) throws -> MediaEntry {
        guard saved.count < 100 else { throw LibraryError.full }
        let ext = source.pathExtension.lowercased()
        guard source.isFileURL, ["mp4", "mov", "m4v"].contains(ext) else { throw LibraryError.invalidMovie }
        try fm.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
        let id = UUID()
        let filename = id.uuidString + "." + ext
        let target = mediaDirectory.appendingPathComponent(filename)
        try fm.copyItem(at: source, to: target)
        let entry = MediaEntry(id: id, title: String(source.deletingPathExtension().lastPathComponent.prefix(100)), location: filename, kind: .file)
        do { try persist([entry] + saved) } catch { try? fm.removeItem(at: target); throw error }
        return entry
    }
    func remove(_ entry: MediaEntry) throws {
        guard let current = saved.first(where: { $0.id == entry.id }) else { throw LibraryError.invalidEntry }
        let file = current.kind == .file ? url(for: current) : nil
        try persist(saved.filter { $0.id != current.id })
        if let file { try? fm.removeItem(at: file) }
    }
    private func persist(_ values: [MediaEntry]) throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(values).write(to: index, options: .atomic)
        saved = values
        NotificationCenter.default.post(name: Self.changed, object: self)
    }
}
