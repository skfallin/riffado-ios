import Foundation

/// Turns whatever the user typed into a clean base URL for the Riffado server.
enum ServerURL {
    enum Failure: Error, Equatable, LocalizedError {
        case empty
        case invalid

        var errorDescription: String? {
            switch self {
            case .empty: "Enter your server address."
            case .invalid: "That does not look like a valid http or https address."
            }
        }
    }

    static func normalize(_ input: String) throws -> URL {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Failure.empty }

        if !text.contains("://") {
            let scheme = isLocalHost(hostPart(of: text)) ? "http" : "https"
            text = "\(scheme)://\(text)"
        }

        guard var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              !host.contains(" ")
        else { throw Failure.invalid }

        components.scheme = scheme
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil

        var path = components.path
        while path.hasSuffix("/") { path.removeLast() }
        if path.lowercased().hasSuffix("/api/v1") { path.removeLast("/api/v1".count) }
        components.path = path

        guard let url = components.url else { throw Failure.invalid }
        return url
    }

    /// True when the key would travel over plain http to a host outside the LAN, VPN or loopback.
    /// shortcut: any IPv6 literal counts as local, tighten if public IPv6 hosts over http show up.
    static func sendsKeyInClear(_ url: URL) -> Bool {
        guard url.scheme == "http", let host = url.host?.lowercased() else { return false }
        return !isLocalHost(host.contains(":") ? "[\(host)]" : host)
    }

    /// Host without scheme-less path, credentials or port.
    private static func hostPart(of text: String) -> String {
        var host = text
        if let end = host.firstIndex(where: { "/?#".contains($0) }) { host = String(host[..<end]) }
        if let at = host.lastIndex(of: "@") { host = String(host[host.index(after: at)...]) }
        if host.hasPrefix("[") { return host }
        if let colon = host.lastIndex(of: ":") { host = String(host[..<colon]) }
        return host.lowercased()
    }

    /// Hosts that realistically sit behind a LAN or VPN and rarely have a certificate.
    private static func isLocalHost(_ host: String) -> Bool {
        if host.hasPrefix("[") { return true }
        if host == "localhost" || !host.contains(".") { return true }
        if [".local", ".lan", ".home", ".internal", ".home.arpa"].contains(where: host.hasSuffix) { return true }

        let octets = host.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else { return false }
        switch (octets[0], octets[1]) {
        case (10, _), (127, _), (192, 168), (169, 254): return true
        case (172, 16...31): return true
        case (100, 64...127): return true
        default: return false
        }
    }
}
