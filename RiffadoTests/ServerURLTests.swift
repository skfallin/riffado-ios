import Foundation
import Testing
@testable import Riffado

@Suite struct ServerURLTests {
    @Test(arguments: [
        ("192.168.1.20:3000", "http://192.168.1.20:3000"),
        ("10.0.0.5", "http://10.0.0.5"),
        ("172.20.1.1:8080", "http://172.20.1.1:8080"),
        ("nas.local:3000/", "http://nas.local:3000"),
        ("nas:3000", "http://nas:3000"),
        ("localhost:3000", "http://localhost:3000"),
        ("riffado.example.com", "https://riffado.example.com"),
        ("172.32.0.1", "https://172.32.0.1"),
        ("https://riffado.example.com/api/v1/", "https://riffado.example.com"),
        ("  https://example.com/riffado/  ", "https://example.com/riffado"),
        ("http://nas.local:3000/api/v1", "http://nas.local:3000"),
        ("https://user:pw@example.com/?a=1#frag", "https://example.com"),
    ])
    func normalizes(input: String, expected: String) throws {
        #expect(try ServerURL.normalize(input).absoluteString == expected)
    }

    @Test(arguments: [
        ("http://nas.local:3000", false),
        ("http://192.168.1.20:3000", false),
        ("http://100.101.102.103", false),
        ("http://localhost:3000", false),
        ("http://riffado.example.com", true),
        ("http://8.8.8.8:3000", true),
        ("http://172.32.0.1", true),
        ("https://riffado.example.com", false),
    ])
    func flagsKeyInClear(input: String, expected: Bool) throws {
        #expect(ServerURL.sendsKeyInClear(try ServerURL.normalize(input)) == expected)
    }

    @Test(arguments: ["", "   ", "http://", "ftp://example.com", "not a url"])
    func rejects(input: String) {
        #expect(throws: ServerURL.Failure.self) { try ServerURL.normalize(input) }
    }
}
