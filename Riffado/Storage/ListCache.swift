import Foundation

/// Disk copy of the first page of recordings so launch shows content before the network answers.
struct ListCache: Sendable {
    let fileURL: URL

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        fileURL = base.appending(path: "recordings-first-page.json")
    }

    func load() -> RecordingsPage? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(RecordingsPage.self, from: data)
    }

    func save(_ page: RecordingsPage) {
        guard let data = try? JSONEncoder().encode(page) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
