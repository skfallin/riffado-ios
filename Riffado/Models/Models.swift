import Foundation

struct Device: Codable, Hashable, Sendable {
    let serialNumber: String
    let name: String?
    let model: String?

    var displayName: String? {
        [name, model].compactMap { $0 }.first { !$0.isEmpty }
    }
}

struct Recording: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let createdAt: Date
    let updatedAt: Date
    let recordedAt: Date
    let durationMs: Int
    let filesizeBytes: Int
    let device: Device?
    let hasTranscription: Bool
    let hasSummary: Bool

    var duration: TimeInterval { Double(durationMs) / 1000 }

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled recording" : title
    }
}

struct RecordingsPage: Codable, Hashable, Sendable {
    let data: [Recording]
    let nextCursor: String?
    let hasMore: Bool
}

struct Transcript: Codable, Hashable, Sendable {
    let source: String
    let language: String?
    let text: String
    let provider: String
    let model: String
    let createdAt: Date
}

struct Summary: Codable, Hashable, Sendable {
    let text: String?
    let actionItems: [String]?
    let keyPoints: [String]?
    let provider: String
    let model: String
    let createdAt: Date

    var isEmpty: Bool {
        (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (actionItems ?? []).isEmpty
            && (keyPoints ?? []).isEmpty
    }
}

/// The detail payload is the list item plus transcripts and the summary, all in one object.
struct RecordingDetail: Hashable, Sendable {
    let recording: Recording
    let transcript: Transcript?
    let transcripts: [Transcript]
    let summary: Summary?

    /// The primary transcript first, then the others, without duplicates.
    var orderedTranscripts: [Transcript] {
        guard let primary = transcript else { return transcripts }
        return [primary] + transcripts.filter { $0.source != primary.source }
    }
}

extension RecordingDetail: Decodable {
    private enum CodingKeys: String, CodingKey {
        case transcript, transcripts, summary
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        recording = try Recording(from: decoder)
        transcript = try container.decodeIfPresent(Transcript.self, forKey: .transcript)
        transcripts = try container.decodeIfPresent([Transcript].self, forKey: .transcripts) ?? []
        summary = try container.decodeIfPresent(Summary.self, forKey: .summary)
    }
}

enum APIDecoder {
    static func make() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date(raw, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) {
                return date
            }
            if let date = try? Date(raw, strategy: Date.ISO8601FormatStyle()) {
                return date
            }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid ISO 8601 date: \(raw)")
            )
        }
        return decoder
    }
}
