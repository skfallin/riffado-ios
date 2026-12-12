import SwiftUI

struct SettingsView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AudioPlayer.self) private var player
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    LabeledContent("Address") {
                        Text(session.serverURL?.absoluteString ?? "Not connected")
                            .textSelection(.enabled)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Status") {
                        Label(session.isSignedIn ? "Signed in" : "Signed out", systemImage: session.isSignedIn ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(session.isSignedIn ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                    }
                    LabeledContent("Access", value: "Read only")
                }

                Section {
                    Button("Sign out", role: .destructive) { confirmSignOut = true }
                } footer: {
                    Text("Removes the API key from this iPhone and clears the saved list.")
                }

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Sign out of this server?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    player.stop()
                    session.signOut()
                }
            }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

#Preview {
    SettingsView().environment(SessionStore()).environment(AudioPlayer())
}
