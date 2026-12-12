import SwiftUI
import UIKit

struct RecordingDetailView: View {
    private enum Tab: Hashable { case summary, transcript }

    let recording: Recording
    let api: any RecordingsAPI

    @Environment(SessionStore.self) private var session
    @Environment(AudioPlayer.self) private var player
    @State private var store: RecordingDetailStore
    @State private var tab: Tab?
    @State private var sourceIndex = 0
    @State private var copied = false

    init(recording: Recording, api: any RecordingsAPI) {
        self.recording = recording
        self.api = api
        _store = State(initialValue: RecordingDetailStore(api: api, id: recording.id))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                content
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .safeAreaBar(edge: .bottom) {
            PlayerBar(recording: recording, api: api)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .toolbarVisibility(.hidden, for: .tabBar)
        .task { await store.load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(recording.displayTitle)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(recording.recordedAt.formatted(date: .complete, time: .shortened))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 14) {
                Label(Formatters.duration(recording.duration), systemImage: "clock")
                    .accessibilityLabel("Duration \(Formatters.spokenDuration(recording.duration))")
                if let device = recording.device?.displayName {
                    Label(device, systemImage: "mic")
                        .accessibilityLabel("Device \(device)")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)

            if let other = player.current, other.id != recording.id {
                Label("Now playing: \(other.title)", systemImage: "waveform")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            VStack(alignment: .leading, spacing: 12) {
                ForEach(0..<7, id: \.self) { index in
                    Text(String(repeating: "Loading content ", count: index.isMultiple(of: 3) ? 3 : 5))
                        .lineLimit(index.isMultiple(of: 3) ? 1 : 2)
                }
            }
            .redacted(reason: .placeholder)
            .pulsing()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading")
        case .failed(let message):
            ContentUnavailableView {
                Label("Could not load this recording", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                if store.isUnauthorized {
                    Button("Update API key") {
                        player.stop()
                        session.signOut()
                    }
                    .buttonStyle(.glassProminent)
                } else {
                    Button("Try again") { Task { await store.load() } }
                        .buttonStyle(.glassProminent)
                }
            }
        case .loaded(let detail):
            loaded(detail)
        }
    }

    @ViewBuilder
    private func loaded(_ detail: RecordingDetail) -> some View {
        let summary = detail.summary.flatMap { $0.isEmpty ? nil : $0 }
        let transcripts = detail.orderedTranscripts
        let selected = resolvedTab(hasSummary: summary != nil)

        if summary == nil && transcripts.isEmpty {
            ContentUnavailableView(
                "Nothing to read yet",
                systemImage: "text.page.slash",
                description: Text("This recording has no transcript or summary on your server.")
            )
        } else {
            Picker("Content", selection: Binding(get: { selected }, set: { tab = $0 })) {
                Text("Summary").tag(Tab.summary)
                Text("Transcript").tag(Tab.transcript)
            }
            .pickerStyle(.segmented)

            switch selected {
            case .summary:
                if let summary {
                    SummaryView(summary: summary)
                } else {
                    missing("No summary yet", symbol: "sparkles", detail: "This recording has not been summarized on your server.")
                }
            case .transcript:
                if transcripts.isEmpty {
                    missing("No transcript yet", symbol: "text.alignleft", detail: "This recording has not been transcribed on your server.")
                } else {
                    if transcripts.count > 1 {
                        Picker("Source", selection: $sourceIndex) {
                            ForEach(Array(transcripts.enumerated()), id: \.offset) { index, item in
                                Text(item.source.capitalized).tag(index)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    TranscriptView(transcript: transcripts[min(sourceIndex, transcripts.count - 1)])
                }
            }
        }
    }

    private func missing(_ title: String, symbol: String, detail: String) -> some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(detail))
    }

    private func resolvedTab(hasSummary: Bool) -> Tab {
        tab ?? (hasSummary ? .summary : .transcript)
    }

    private var shareText: String {
        guard let detail = store.detail else { return "" }
        let transcripts = detail.orderedTranscripts
        let selected = resolvedTab(hasSummary: detail.summary.map { !$0.isEmpty } ?? false)
        return ShareText.make(
            title: recording.displayTitle,
            detail: detail,
            section: selected == .summary ? .summary : .transcript,
            transcript: transcripts.isEmpty ? nil : transcripts[min(sourceIndex, transcripts.count - 1)]
        )
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                UIPasteboard.general.string = shareText
                copied = true
                AccessibilityNotification.Announcement("Copied").post()
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
            } label: {
                Label("Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .disabled(shareText.isEmpty)
            .sensoryFeedback(.success, trigger: copied) { _, new in new }

            ShareLink(item: shareText) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .disabled(shareText.isEmpty)
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        RecordingDetailView(recording: Fixtures.recordings[0], api: FixtureAPI())
    }
    .environment(AudioPlayer())
    .environment(SessionStore.demo())
}
#endif
