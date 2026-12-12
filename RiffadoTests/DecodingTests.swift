import Foundation
import Testing
@testable import Riffado

/// Payloads mirror `serialize.ts` in the Riffado server.
private let listJSON = """
{
  "data": [
    {
      "id": "rec_1",
      "title": "Weekly sync",
      "created_at": "2026-03-01T09:00:00.123Z",
      "updated_at": "2026-03-01T10:00:00.000Z",
      "recorded_at": "2026-03-01T08:30:00.500Z",
      "duration_ms": 125000,
      "filesize_bytes": 2000000,
      "device": { "serial_number": "888A", "name": "Plaud Note", "model": "Note Pro" },
      "has_transcription": true,
      "has_summary": false,
      "links": { "self": "/api/v1/recordings/rec_1", "audio": "/api/v1/recordings/rec_1/audio" }
    },
    {
      "id": "rec_2",
      "title": "No device",
      "created_at": "2026-03-01T09:00:00Z",
      "updated_at": "2026-03-01T09:00:00Z",
      "recorded_at": "2026-03-01T09:00:00Z",
      "duration_ms": 1000,
      "filesize_bytes": 16000,
      "device": null,
      "has_transcription": false,
      "has_summary": false
    }
  ],
  "next_cursor": "abc",
  "has_more": true
}
"""

private let detailJSON = """
{
  "id": "rec_1",
  "title": "Weekly sync",
  "created_at": "2026-03-01T09:00:00.123Z",
  "updated_at": "2026-03-01T10:00:00.000Z",
  "recorded_at": "2026-03-01T08:30:00.500Z",
  "duration_ms": 125000,
  "filesize_bytes": 2000000,
  "device": { "serial_number": "888A" },
  "has_transcription": true,
  "has_summary": true,
  "transcript": {
    "source": "server", "language": "en", "text": "Hello there.",
    "provider": "OpenAI", "model": "whisper-1", "created_at": "2026-03-01T09:05:00.000Z"
  },
  "transcripts": [
    {
      "source": "server", "language": "en", "text": "Hello there.",
      "provider": "OpenAI", "model": "whisper-1", "created_at": "2026-03-01T09:05:00.000Z"
    },
    {
      "source": "browser", "text": "Hello.",
      "provider": "browser", "model": "whisper-tiny", "created_at": "2026-03-01T09:06:00.000Z"
    }
  ],
  "summary": {
    "text": "## Notes\\n- one",
    "action_items": ["Send recap"],
    "key_points": null,
    "provider": "Anthropic", "model": "claude", "created_at": "2026-03-01T09:10:00.000Z"
  }
}
"""

@Suite struct DecodingTests {
    @Test func listPageDecodes() throws {
        let page = try APIDecoder.make().decode(RecordingsPage.self, from: Data(listJSON.utf8))
        #expect(page.data.count == 2)
        #expect(page.nextCursor == "abc")
        #expect(page.hasMore)

        let first = page.data[0]
        #expect(first.durationMs == 125_000)
        #expect(first.duration == 125)
        #expect(first.device?.displayName == "Plaud Note")
        #expect(first.hasTranscription && !first.hasSummary)
        // Fractional seconds survive.
        #expect(first.createdAt.timeIntervalSince1970.truncatingRemainder(dividingBy: 1) > 0.1)

        #expect(page.data[1].device == nil)
    }

    @Test func detailDecodes() throws {
        let detail = try APIDecoder.make().decode(RecordingDetail.self, from: Data(detailJSON.utf8))
        #expect(detail.recording.id == "rec_1")
        #expect(detail.recording.device?.displayName == nil)
        #expect(detail.transcript?.text == "Hello there.")
        #expect(detail.transcripts.count == 2)
        #expect(detail.transcripts[1].language == nil)
        #expect(detail.orderedTranscripts.map(\.source) == ["server", "browser"])
        #expect(detail.summary?.actionItems == ["Send recap"])
        #expect(detail.summary?.keyPoints == nil)
        #expect(detail.summary?.isEmpty == false)
    }

    @Test func detailWithoutTranscriptOrSummary() throws {
        let json = """
        {"id":"r","title":"t","created_at":"2026-03-01T09:00:00Z","updated_at":"2026-03-01T09:00:00Z",
         "recorded_at":"2026-03-01T09:00:00Z","duration_ms":1,"filesize_bytes":1,"device":null,
         "has_transcription":false,"has_summary":false,"transcript":null,"transcripts":[],"summary":null}
        """
        let detail = try APIDecoder.make().decode(RecordingDetail.self, from: Data(json.utf8))
        #expect(detail.transcript == nil)
        #expect(detail.summary == nil)
        #expect(detail.orderedTranscripts.isEmpty)
    }

    @Test func invalidDateFails() {
        let json = #"{"data":[],"next_cursor":null,"has_more":false}"#
        #expect(throws: Never.self) { try APIDecoder.make().decode(RecordingsPage.self, from: Data(json.utf8)) }
        let bad = listJSON.replacingOccurrences(of: "2026-03-01T09:00:00Z", with: "yesterday")
        #expect(throws: DecodingError.self) { try APIDecoder.make().decode(RecordingsPage.self, from: Data(bad.utf8)) }
    }
}
