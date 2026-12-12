import SwiftUI

@main
struct RiffadoApp: App {
    @State private var session = RiffadoApp.makeSession()
    @State private var player = AudioPlayer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(player)
        }
    }

    private static func makeSession() -> SessionStore {
        #if DEBUG
        if CommandLine.arguments.contains("-demo") { return .demo() }
        #endif
        return SessionStore()
    }
}
