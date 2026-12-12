import Foundation

enum APIError: Error, Equatable, LocalizedError {
    case unauthorized
    case forbidden(String?)
    case notFound
    case rateLimited(retryAfter: TimeInterval?)
    case server(status: Int, message: String?)
    case network(String)
    case decoding
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            "The server rejected the API key."
        case .forbidden(let message):
            message ?? "This API key cannot access that."
        case .notFound:
            "Not found on the server."
        case .rateLimited:
            "Too many requests. Try again in a moment."
        case .server(let status, let message):
            message ?? "The server returned an error (\(status))."
        case .network(let detail):
            "Cannot reach the server. \(detail)"
        case .decoding, .invalidResponse:
            "The server sent an unexpected response. Check the address."
        }
    }
}

extension Error {
    var isUnauthorized: Bool { (self as? APIError) == .unauthorized }

    /// Short message for the UI.
    var userMessage: String {
        (self as? LocalizedError)?.errorDescription ?? localizedDescription
    }
}
