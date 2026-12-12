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
    private let api: any RecordingsAPI

    init(api: any RecordingsAPI, cache: ListCache) {
        self.api = api
        _store = State(initialValue: RecordingsStore(api: api, cache: cache))
    }

    private var showMiniPlayer: Bool {
        guard let current = player.current else { return false }
        return tab != .recordings || selectedID != current.id
    }

    private func open(_ id: String) {
        selectedID = id
        tab = .recordings
    }

    var body: some View {
        TabView(selection: $tab) {
            SwiftUI.Tab("Recordings", systemImage: "waveform", value: Tab.recordings) {
                RecordingsView(selectedID: $selectedID)
                    .environment(store)
                    .miniPlayerFallback(isEnabled: showMiniPlayer, api: api, open: open)
            }
            SwiftUI.Tab("Settings", systemImage: "gearshape", value: Tab.settings) {
                SettingsView()
                    .miniPlayerFallback(isEnabled: showMiniPlayer, api: api, open: open)
            }
        }
        .miniPlayer(isEnabled: showMiniPlayer, api: api, open: open)
    }
}

private extension View {
    @ViewBuilder
    func miniPlayer(isEnabled: Bool, api: any RecordingsAPI, open: @escaping (String) -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isEnabled) { MiniPlayer(api: api, open: open) }
        } else {
            self
        }
    }

    /// iOS 26.0 has no tab bar accessory, so the mini player sits above the tab bar inside each tab.
    @ViewBuilder
    func miniPlayerFallback(isEnabled: Bool, api: any RecordingsAPI, open: @escaping (String) -> Void) -> some View {
        if #available(iOS 26.1, *) {
            self
        } else {
            safeAreaInset(edge: .bottom) {
                if isEnabled {
                    MiniPlayer(api: api, open: open)
                        .padding(.vertical, 4)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.horizontal, 12)
                }
            }
        }
    }
}
