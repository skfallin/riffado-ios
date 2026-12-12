import Foundation

/// Where AVPlayer should load a recording from.
struct AudioSource: Sendable, Equatable {
    let url: URL
    /// Empty when the URL is a pre-signed storage link that must not receive our key.
    let headers: [String: String]
}

protocol RecordingsAPI: Sendable {
    func listRecordings(limit: Int, cursor: String?) async throws -> RecordingsPage
    func recording(id: String) async throws -> RecordingDetail
    func audioSource(id: String) async throws -> AudioSource
}

/// Refuses redirects so the audio endpoint's 302 to a pre-signed URL can be read, not followed.
private final class RedirectBlocker: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}

actor APIClient: RecordingsAPI {
    private static let maxRateLimitRetries = 2
    private static let maxRetryDelay: TimeInterval = 10

    private let baseURL: URL
    private let apiKey: String
    private let session: URLSession
    private let resolver: URLSession
    private let decoder = APIDecoder.make()

    init(baseURL: URL, apiKey: String, session: URLSession? = nil) {
        self.baseURL = baseURL
        self.apiKey = apiKey

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.waitsForConnectivity = false
        self.session = session ?? URLSession(configuration: configuration)
        self.resolver = URLSession(configuration: configuration, delegate: RedirectBlocker(), delegateQueue: nil)
    }

    func listRecordings(limit: Int, cursor: String?) async throws -> RecordingsPage {
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        return try await get(path: "api/v1/recordings", query: query)
    }

    func recording(id: String) async throws -> RecordingDetail {
        try await get(path: "api/v1/recordings/\(id)")
    }

    func audioSource(id: String) async throws -> AudioSource {
        let url = baseURL.appending(path: "api/v1/recordings/\(id)/audio")
        var request = authorizedRequest(url)
        request.setValue("bytes=0-0", forHTTPHeaderField: "Range")

        let (data, response) = try await perform(request, using: resolver)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

        if (300..<400).contains(http.statusCode) {
            guard let location = http.value(forHTTPHeaderField: "Location"),
                  let signed = URL(string: location, relativeTo: url)?.absoluteURL
            else { throw APIError.invalidResponse }
            return AudioSource(url: signed, headers: [:])
        }
        if (200..<300).contains(http.statusCode) {
            return AudioSource(url: url, headers: ["Authorization": "Bearer \(apiKey)"])
        }
        throw error(for: http, data: data)
    }

    private func get<T: Decodable>(path: String, query: [URLQueryItem] = []) async throws -> T {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)
        if !query.isEmpty { components?.queryItems = query }
        guard let url = components?.url else { throw APIError.invalidResponse }

        var attempt = 0
        while true {
            let (data, response) = try await perform(authorizedRequest(url), using: session)
            guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

            if (200..<300).contains(http.statusCode) {
                do {
                    return try decoder.decode(T.self, from: data)
                } catch {
                    throw APIError.decoding
                }
            }

            let failure = error(for: http, data: data)
            guard case .rateLimited(let retryAfter) = failure, attempt < Self.maxRateLimitRetries else {
                throw failure
            }
            attempt += 1
            let delay = min(retryAfter ?? 2, Self.maxRetryDelay)
            try await Task.sleep(for: .seconds(delay))
        }
    }

    private func authorizedRequest(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func perform(_ request: URLRequest, using session: URLSession) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw APIError.network(error.localizedDescription)
        }
    }

    private func error(for response: HTTPURLResponse, data: Data) -> APIError {
        struct Envelope: Decodable { let error: String? }
        let message = (try? JSONDecoder().decode(Envelope.self, from: data))?.error

        switch response.statusCode {
        case 401: return .unauthorized
        case 403: return .forbidden(message)
        case 404: return .notFound
        case 429:
            let header = response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            return .rateLimited(retryAfter: header)
        default: return .server(status: response.statusCode, message: message)
        }
    }
}
