import Foundation
import Observation

@Observable @MainActor
final class SessionStore {
    private static let keyAccount = "api-key"
    private static let urlDefaultsKey = "serverURL"

    private(set) var serverURL: URL?
    private(set) var api: (any RecordingsAPI)?

    @ObservationIgnored private let keychain: KeychainStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored let cache: ListCache
    @ObservationIgnored private let makeAPI: @Sendable (URL, String) -> any RecordingsAPI

    var isSignedIn: Bool { api != nil }

    init(
        keychain: KeychainStore = KeychainStore(service: "com.skfallin.riffado"),
        defaults: UserDefaults = .standard,
        cache: ListCache = ListCache(),
        makeAPI: @escaping @Sendable (URL, String) -> any RecordingsAPI = { APIClient(baseURL: $0, apiKey: $1) }
    ) {
        self.keychain = keychain
        self.defaults = defaults
        self.cache = cache
        self.makeAPI = makeAPI

        if let raw = defaults.string(forKey: Self.urlDefaultsKey),
           let url = URL(string: raw),
           let key = keychain.read(account: Self.keyAccount) {
            serverURL = url
            api = makeAPI(url, key)
        }
    }

    /// Validates the credentials against the list endpoint, then stores them.
    func signIn(server: String, apiKey: String) async throws {
        let url = try ServerURL.normalize(server)
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw APIError.unauthorized }

        let candidate = makeAPI(url, key)
        do {
            _ = try await candidate.listRecordings(limit: 1, cursor: nil)
        } catch APIError.notFound {
            throw APIError.invalidResponse
        }

        try keychain.write(key, account: Self.keyAccount)
        defaults.set(url.absoluteString, forKey: Self.urlDefaultsKey)
        cache.clear()
        serverURL = url
        api = candidate
    }

    func signOut() {
        keychain.delete(account: Self.keyAccount)
        defaults.removeObject(forKey: Self.urlDefaultsKey)
        cache.clear()
        serverURL = nil
        api = nil
    }

    #if DEBUG
    /// Launch with `-demo` to browse fixtures without a server.
    static func demo() -> SessionStore {
        let store = SessionStore(
            keychain: KeychainStore(service: "com.skfallin.riffado.demo"),
            defaults: UserDefaults(suiteName: "com.skfallin.riffado.demo") ?? .standard,
            cache: ListCache(directory: FileManager.default.temporaryDirectory.appending(path: "riffado-demo"))
        )
        store.serverURL = URL(string: "http://riffado.local:3000")
        store.api = FixtureAPI()
        return store
    }
    #endif
}
