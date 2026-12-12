import SwiftUI

struct RootView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        if let api = session.api {
            MainTabs(api: api, cache: session.cache)
                .id(session.serverURL)
        } else {
            SignInView()
        }
    }
}

private struct MainTabs: View {
    private enum Tab: Hashable { case recordings, settings }

    @Environment(AudioPlayer.self) private var player
    @State private var store: RecordingsStore
    @State private var tab = Tab.recordings
    @State private var selectedID: Recording.ID?

    init(api: any RecordingsAPI, cache: ListCache) {
        _store = State(initialValue: RecordingsStore(api: api, cache: cache))
    }

    private var showMiniPlayer: Bool {
        guard let current = player.current else { return false }
        return tab != .recordings || selectedID != current.id
    }

    var body: some View {
        TabView(selection: $tab) {
            SwiftUI.Tab("Recordings", systemImage: "waveform", value: Tab.recordings) {
                RecordingsView(selectedID: $selectedID)
                    .environment(store)
            }
            SwiftUI.Tab("Settings", systemImage: "gearshape", value: Tab.settings) {
                SettingsView()
            }
        }
        .miniPlayer(isEnabled: showMiniPlayer) { id in
            selectedID = id
            tab = .recordings
        }
    }
}

private extension View {
    @ViewBuilder
    func miniPlayer(isEnabled: Bool, open: @escaping (String) -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isEnabled) { MiniPlayer(open: open) }
        } else {
            self
        }
    }
}
