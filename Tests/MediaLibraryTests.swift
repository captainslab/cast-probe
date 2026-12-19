import Foundation

@main struct MediaLibraryTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let library = MediaLibrary(directory: root)
        precondition(library.entries.count == 1)
        precondition(MediaLibrary.validRemoteURL("https://example.org/video.m3u8") != nil)
        for invalid in ["http://example.org/a.mp4", "file:///tmp/video.mp4", "https://", "https://user:pw@example.org/a.mp4", "javascript:alert(1)"] {
            precondition(MediaLibrary.validRemoteURL(invalid) == nil, invalid)
        }
        let remote = try library.addRemote("https://example.org/video.m3u8", title: "My stream")
        let duplicate = try library.addRemote("https://example.org/video.m3u8", title: "Duplicate")
        precondition(remote.id == duplicate.id && library.entries.count == 2)
        let restored = MediaLibrary(directory: root)
        precondition(restored.entries.first?.title == "My stream")
        let file = root.appendingPathComponent("source.mp4")
        try Data([1,2,3]).write(to: file)
        let imported = try restored.importMovie(file)
        let local = restored.url(for: imported)!
        precondition(local != file && fm.fileExists(atPath: local.path))
        precondition(restored.url(for: MediaEntry(id: UUID(), title: "bad", location: "../outside.mp4", kind: .file)) == nil)
        try restored.remove(imported)
        precondition(!fm.fileExists(atPath: local.path))
        try restored.remove(remote)
        precondition(restored.entries.count == 1)
        precondition(MediaLibrary(directory: root).entries.count == 1)
        print("PASS: URL validation, persistence, deduplication, import, path confinement and deletion")
    }
}
