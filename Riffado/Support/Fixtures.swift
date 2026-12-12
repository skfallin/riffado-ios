#if DEBUG
import Foundation

/// Sample data for previews and the `-demo` launch argument. Never compiled into release builds.
enum Fixtures {
    private static let device = Device(serialNumber: "888A1B2C3D", name: "Plaud Note", model: "Note Pro")

    private static func make(
        _ id: String, _ title: String, daysAgo: Int, hour: Int, minutes: Double,
        transcript: Bool = true, summary: Bool = true, device: Device? = Fixtures.device
    ) -> Recording {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        let date = calendar.date(bySettingHour: hour, minute: 12, second: 0, of: day) ?? day
        let seconds = minutes * 60
        return Recording(
            id: id, title: title, createdAt: date, updatedAt: date, recordedAt: date,
            durationMs: Int(seconds * 1000), filesizeBytes: Int(seconds * 16_000),
            device: device, hasTranscription: transcript, hasSummary: summary
        )
    }

    static let recordings: [Recording] = [
        make("demo-1", "Weekly product sync", daysAgo: 0, hour: 10, minutes: 34),
        make("demo-2", "Voice memo: pricing ideas", daysAgo: 0, hour: 8, minutes: 2.5, summary: false),
        make("demo-3", "Interview with Marta, backend candidate", daysAgo: 1, hour: 16, minutes: 52),
        make("demo-4", "Walk and talk: roadmap thoughts", daysAgo: 1, hour: 9, minutes: 18, transcript: false, summary: false),
        make("demo-5", "Customer call: onboarding feedback", daysAgo: 2, hour: 15, minutes: 27),
        make("demo-6", "Lecture: distributed systems, part 3", daysAgo: 3, hour: 11, minutes: 78),
        make("demo-7", "Grocery and errands list", daysAgo: 3, hour: 7, minutes: 1.2, device: nil),
        make("demo-8", "Design review: mobile app", daysAgo: 5, hour: 14, minutes: 41),
        make("demo-9", "Planning the NAS migration", daysAgo: 6, hour: 19, minutes: 12),
        make("demo-10", "Quarterly retro", daysAgo: 9, hour: 10, minutes: 63),
        make("demo-11", "Podcast notes: local-first software", daysAgo: 12, hour: 18, minutes: 22),
        make("demo-12", "Conversation with the landlord", daysAgo: 20, hour: 17, minutes: 9, summary: false),
    ]

    private static let summaryText = """
    ## Overview
    The team reviewed progress on the **mobile client** and agreed on the scope for the next release.

    ## Decisions
    - Ship read-only browsing first, *editing* later
    - Keep the server API unchanged for now
    - Review the player behaviour on slow networks

    > Simple beats clever when the data lives on someone's NAS.
    """

    private static func transcript(source: String, _ text: String) -> Transcript {
        Transcript(source: source, language: "en", text: text, provider: "Whisper", model: "large-v3", createdAt: .now)
    }

    static func detail(for id: String) -> RecordingDetail? {
        guard let recording = recordings.first(where: { $0.id == id }) else { return nil }
        let primary = recording.hasTranscription
            ? transcript(source: "server", """
            Okay, let's get started. First item is the mobile client.

            We agreed last week to ship browsing first. Playback works, the player keeps going in the background.

            Next, the API. Nothing needs to change on the server for this release.

            Let's wrap up here and meet again on Thursday.
            """)
            : nil
        let extra = recording.id == "demo-1"
            ? [transcript(source: "browser", "Okay, let's get started. First item is the mobile client. We agreed last week to ship browsing first.")]
            : []
        let summary = recording.hasSummary
            ? Summary(
                text: summaryText,
                actionItems: ["Send the TestFlight build to the team", "Write the release notes", "Check playback on a slow connection"],
                keyPoints: ["Read-only first release", "No server changes required", "Background audio is working"],
                provider: "Anthropic", model: "claude-sonnet", createdAt: .now
            )
            : nil
        return RecordingDetail(
            recording: recording,
            transcript: primary,
            transcripts: (primary.map { [$0] } ?? []) + extra,
            summary: summary
        )
    }
}

struct FixtureAPI: RecordingsAPI {
    func listRecordings(limit: Int, cursor: String?) async throws -> RecordingsPage {
        try await Task.sleep(for: .milliseconds(350))
        let start = cursor.flatMap(Int.init) ?? 0
        let end = min(start + limit, Fixtures.recordings.count)
        let hasMore = end < Fixtures.recordings.count
        return RecordingsPage(
            data: Array(Fixtures.recordings[start..<end]),
            nextCursor: hasMore ? String(end) : nil,
            hasMore: hasMore
        )
    }

    func recording(id: String) async throws -> RecordingDetail {
        try await Task.sleep(for: .milliseconds(250))
        guard let detail = Fixtures.detail(for: id) else { throw APIError.notFound }
        return detail
    }

    func audioSource(id: String) async throws -> AudioSource {
        throw APIError.server(status: 404, message: "Audio is not available in demo mode.")
    }
}
#endif
