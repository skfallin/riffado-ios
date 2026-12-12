import Foundation
import Observation

@Observable @MainActor
final class RecordingDetailStore {
    enum Phase {
        case loading
        case loaded(RecordingDetail)
        case failed(String)
    }

    private(set) var phase: Phase = .loading
    private(set) var isUnauthorized = false

    @ObservationIgnored private let api: any RecordingsAPI
    @ObservationIgnored private let id: String

    init(api: any RecordingsAPI, id: String) {
        self.api = api
        self.id = id
    }

    var detail: RecordingDetail? {
        if case .loaded(let detail) = phase { detail } else { nil }
    }

    func load() async {
        phase = .loading
        isUnauthorized = false
        do {
            phase = .loaded(try await api.recording(id: id))
        } catch is CancellationError {
        } catch {
            isUnauthorized = error.isUnauthorized
            phase = .failed(error.userMessage)
        }
    }
}

enum ShareText {
    enum Section { case summary, transcript }

    static func make(title: String, detail: RecordingDetail?, section: Section, transcript: Transcript?) -> String {
        guard let detail else { return "" }
        switch section {
        case .summary:
            guard let summary = detail.summary, !summary.isEmpty else { return "" }
            var parts = [title]
            if let text = summary.text, !text.isEmpty { parts.append(text) }
            if let points = summary.keyPoints, !points.isEmpty {
                parts.append("Key points\n" + points.map { "- \($0)" }.joined(separator: "\n"))
            }
            if let items = summary.actionItems, !items.isEmpty {
                parts.append("Action items\n" + items.map { "- \($0)" }.joined(separator: "\n"))
            }
            return parts.joined(separator: "\n\n")
        case .transcript:
            guard let text = transcript?.text, !text.isEmpty else { return "" }
            return "\(title)\n\n\(text)"
        }
    }
}
