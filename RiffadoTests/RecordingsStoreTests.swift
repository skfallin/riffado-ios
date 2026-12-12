import Foundation
import Testing
@testable import Riffado

private actor CallLog {
    private(set) var cursors: [String?] = []
    func record(_ cursor: String?) { cursors.append(cursor) }
}

private struct PagedAPI: RecordingsAPI {
    let pages: [String?: RecordingsPage]
    let log = CallLog()
    var failure: APIError?

    func listRecordings(limit: Int, cursor: String?) async throws -> RecordingsPage {
        await log.record(cursor)
        if let failure { throw failure }
        guard let page = pages[cursor] else { throw APIError.notFound }
        return page
    }

    func recording(id: String) async throws -> RecordingDetail { throw APIError.notFound }
    func audioSource(id: String) async throws -> AudioSource { throw APIError.notFound }
}

private func rec(_ id: String, minutesAgo: Double) -> Recording {
    let date = Date(timeIntervalSinceNow: -minutesAgo * 60)
    return Recording(
        id: id, title: id, createdAt: date, updatedAt: date, recordedAt: date,
        durationMs: 1000, filesizeBytes: 1, device: nil, hasTranscription: false, hasSummary: false
    )
}

private func tempCache() -> ListCache {
    ListCache(directory: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
}

@MainActor
@Suite struct RecordingsStoreTests {
    private func twoPages() -> [String?: RecordingsPage] {
        [
            nil: RecordingsPage(data: [rec("a", minutesAgo: 1), rec("b", minutesAgo: 2)], nextCursor: "c1", hasMore: true),
            "c1": RecordingsPage(data: [rec("b", minutesAgo: 2), rec("c", minutesAgo: 3)], nextCursor: nil, hasMore: false),
        ]
    }

    @Test func loadsFirstPageAndCaches() async {
        let cache = tempCache()
        let store = RecordingsStore(api: PagedAPI(pages: twoPages()), cache: cache)
        await store.start()
        #expect(store.phase == .loaded)
        #expect(store.items.map(\.id) == ["a", "b"])
        #expect(store.hasMore)
        #expect(cache.load()?.data.count == 2)
    }

    @Test func loadMorePassesCursorAndDedupes() async {
        let api = PagedAPI(pages: twoPages())
        let store = RecordingsStore(api: api, cache: tempCache())
        await store.start()
        await store.loadMore()
        #expect(store.items.map(\.id) == ["a", "b", "c"])
        #expect(!store.hasMore)
        #expect(await api.log.cursors == [nil, "c1"])
    }

    @Test func loadMoreStopsWhenExhausted() async {
        let api = PagedAPI(pages: twoPages())
        let store = RecordingsStore(api: api, cache: tempCache())
        await store.start()
        await store.loadMore()
        await store.loadMore()
        #expect(await api.log.cursors.count == 2)
    }

    @Test func prefetchTriggersNearTheEnd() async {
        let api = PagedAPI(pages: twoPages())
        let store = RecordingsStore(api: api, cache: tempCache())
        await store.start()
        await store.loadMoreIfNeeded(current: store.items[0])
        #expect(store.items.count == 3)
    }

    @Test func refreshReplacesItems() async {
        let cache = tempCache()
        cache.save(RecordingsPage(data: [rec("old", minutesAgo: 9)], nextCursor: nil, hasMore: false))
        let store = RecordingsStore(api: PagedAPI(pages: twoPages()), cache: cache)
        await store.start()
        #expect(!store.items.contains { $0.id == "old" })
    }

    @Test func refreshKeepsOlderLoadedPages() async {
        let store = RecordingsStore(api: PagedAPI(pages: twoPages()), cache: tempCache())
        await store.start()
        await store.loadMore()
        await store.refresh()
        #expect(store.items.map(\.id) == ["a", "b", "c"])
        #expect(!store.hasMore)
    }

    @Test func failureWithoutContentShowsFailed() async {
        let api = PagedAPI(pages: [:], failure: .unauthorized)
        let store = RecordingsStore(api: api, cache: tempCache())
        await store.start()
        guard case .failed = store.phase else {
            Issue.record("expected failed phase")
            return
        }
        #expect(store.isUnauthorized)
    }

    @Test func failureKeepsCachedContent() async {
        let cache = tempCache()
        cache.save(RecordingsPage(data: [rec("cached", minutesAgo: 1)], nextCursor: nil, hasMore: false))
        let store = RecordingsStore(api: PagedAPI(pages: [:], failure: .network("offline")), cache: cache)
        await store.start()
        #expect(store.phase == .loaded)
        #expect(store.items.map(\.id) == ["cached"])
        #expect(store.refreshError != nil)
    }
}
