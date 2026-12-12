import SwiftUI

struct RecordingsView: View {
    @Environment(RecordingsStore.self) private var store
    @Environment(SessionStore.self) private var session
    @Environment(AudioPlayer.self) private var player
    @Binding var selectedID: Recording.ID?
    @State private var query = ""

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationTitle("Recordings")
                .searchable(text: $query, prompt: "Search titles")
        } detail: {
            if let recording = store.items.first(where: { $0.id == selectedID }), let api = session.api {
                RecordingDetailView(recording: recording, api: api)
                    .id(recording.id)
            } else {
                ContentUnavailableView("Select a recording", systemImage: "waveform", description: Text("Pick one from the list to read its summary and transcript."))
            }
        }
        .task { await store.start() }
    }

    private var updateKeyButton: some View {
        Button("Update API key") {
            player.stop()
            session.signOut()
        }
    }

    private var filtered: [Recording] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? store.items : store.items.filter { $0.title.localizedStandardContains(text) }
    }

    @ViewBuilder
    private var sidebar: some View {
        switch store.phase {
        case .loading where store.items.isEmpty:
            SkeletonList()
        case .failed(let message) where store.items.isEmpty:
            ContentUnavailableView {
                Label("Could not load recordings", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                if store.isUnauthorized {
                    updateKeyButton.buttonStyle(.glassProminent)
                } else {
                    Button("Try again") { Task { await store.retry() } }
                        .buttonStyle(.glassProminent)
                }
            }
        default:
            if store.items.isEmpty {
                ContentUnavailableView("No recordings yet", systemImage: "waveform", description: Text("Recordings synced to your server appear here. Pull down to refresh."))
                    .refreshable { await store.refresh() }
            } else {
                list
            }
        }
    }

    private var list: some View {
        let sections = Grouping.sections(filtered)
        return List(selection: $selectedID) {
            if let message = store.refreshError {
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if store.isUnauthorized {
                        updateKeyButton.font(.footnote)
                    } else {
                        Button("Try again") { Task { await store.refresh() } }
                            .font(.footnote)
                    }
                }
            }

            ForEach(sections) { section in
                Section(Formatters.dayTitle(section.day)) {
                    ForEach(section.items) { recording in
                        RecordingRow(recording: recording)
                            .tag(recording.id)
                            .onAppear { Task { await store.loadMoreIfNeeded(current: recording) } }
                    }
                }
            }

            footer
        }
        .overlay {
            if sections.isEmpty {
                ContentUnavailableView {
                    Label("No results", systemImage: "magnifyingglass")
                } description: {
                    Text("No loaded recording matches \"\(query)\".")
                } actions: {
                    if store.hasMore {
                        Button("Search older recordings") { Task { await store.loadMore() } }
                    }
                }
            }
        }
        .refreshable { await store.refresh() }
    }

    @ViewBuilder
    private var footer: some View {
        if store.isLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowSeparator(.hidden)
                .accessibilityLabel("Loading more recordings")
        } else if let message = store.loadMoreError {
            VStack(spacing: 8) {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                Button("Try again") { Task { await store.loadMore() } }
            }
            .frame(maxWidth: .infinity)
        } else if store.hasMore && !query.isEmpty {
            Button("Search older recordings") { Task { await store.loadMore() } }
                .frame(maxWidth: .infinity)
        }
    }
}

private struct SkeletonList: View {
    var body: some View {
        List {
            Section {
                ForEach(0..<8, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Recording title placeholder").font(.headline)
                        Text("12:30 \u{00B7} 12 min \u{00B7} Device").font(.subheadline)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Today")
            }
        }
        .redacted(reason: .placeholder)
        .pulsing()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading recordings")
    }
}

#if DEBUG
#Preview {
    @Previewable @State var selected: Recording.ID?
    let api = FixtureAPI()
    RecordingsView(selectedID: $selected)
        .environment(RecordingsStore(api: api, cache: ListCache(directory: FileManager.default.temporaryDirectory)))
        .environment(SessionStore.demo())
        .environment(AudioPlayer())
}
#endif
