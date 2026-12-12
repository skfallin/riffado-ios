import Foundation
import Observation

@Observable @MainActor
final class RecordingsStore {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    static let pageSize = 30
    static let prefetchDistance = 5

    private(set) var items: [Recording] = []
    private(set) var phase: Phase = .loading
    private(set) var hasMore = false
    private(set) var isLoadingMore = false
    private(set) var loadMoreError: String?
    /// The server rejected the API key, so retrying cannot help.
    private(set) var isUnauthorized = false
    /// Set when a refresh fails while older content is still on screen.
    private(set) var refreshError: String?

    @ObservationIgnored private let api: any RecordingsAPI
    @ObservationIgnored private let cache: ListCache
    @ObservationIgnored private var nextCursor: String?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var started = false
    @ObservationIgnored private var loadedBeyondFirstPage = false

    init(api: any RecordingsAPI, cache: ListCache = ListCache()) {
        self.api = api
        self.cache = cache
    }

    /// Shows the cached page right away, then refreshes. Safe to call more than once.
    func start() async {
        guard !started else { return }
        started = true
        if let cached = cache.load() {
            apply(cached, replacing: true)
            phase = .loaded
        }
        await refresh()
    }

    func retry() async {
        phase = .loading
        await refresh()
    }

    func refresh() async {
        generation += 1
        let current = generation
        isLoadingMore = false
        refreshError = nil
        isUnauthorized = false

        do {
            let page = try await api.listRecordings(limit: Self.pageSize, cursor: nil)
            guard current == generation else { return }
            if loadedBeyondFirstPage { merge(firstPage: page) } else { apply(page, replacing: true) }
            cache.save(page)
            phase = .loaded
        } catch is CancellationError {
            started = false
        } catch {
            guard current == generation else { return }
            isUnauthorized = error.isUnauthorized
            if items.isEmpty {
                phase = .failed(error.userMessage)
            } else {
                refreshError = error.userMessage
                phase = .loaded
            }
        }
    }

    func loadMoreIfNeeded(current item: Recording) async {
        guard let index = items.firstIndex(where: { $0.id == item.id }),
              index >= items.count - Self.prefetchDistance
        else { return }
        await loadMore()
    }

    func loadMore() async {
        guard hasMore, !isLoadingMore, let cursor = nextCursor else { return }
        isLoadingMore = true
        loadMoreError = nil
        let current = generation

        do {
            let page = try await api.listRecordings(limit: Self.pageSize, cursor: cursor)
            guard current == generation else { return }
            apply(page, replacing: false)
            loadedBeyondFirstPage = true
        } catch is CancellationError {
        } catch {
            if current == generation {
                loadMoreError = error.userMessage
                isUnauthorized = error.isUnauthorized
            }
        }
        if current == generation { isLoadingMore = false }
    }

    /// Keeps the older pages already loaded, so the selection and the playing item survive a refresh.
    /// Items newer than the fetched page's oldest entry that are absent from it were deleted server-side.
    private func merge(firstPage page: RecordingsPage) {
        let key = { (r: Recording) in (r.recordedAt, r.id) }
        let older = page.data.min { key($0) < key($1) }.map { tail in items.filter { key($0) < key(tail) } } ?? []
        items = (page.data + older).sorted { key($0) > key($1) }
        if older.isEmpty {
            nextCursor = page.nextCursor
            hasMore = page.hasMore && page.nextCursor != nil
            loadedBeyondFirstPage = false
        }
    }

    private func apply(_ page: RecordingsPage, replacing: Bool) {
        var byID = replacing ? [:] : Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        for recording in page.data { byID[recording.id] = recording }
        items = byID.values.sorted { ($0.recordedAt, $0.id) > ($1.recordedAt, $1.id) }
        nextCursor = page.nextCursor
        hasMore = page.hasMore && page.nextCursor != nil
    }
}
