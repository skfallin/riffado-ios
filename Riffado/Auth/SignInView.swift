import SwiftUI

struct SignInView: View {
    private enum Field { case server, key }

    @Environment(SessionStore.self) private var session
    @State private var server = ""
    @State private var apiKey = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?
    @FocusState private var focus: Field?

    private var canSubmit: Bool {
        !server.trimmingCharacters(in: .whitespaces).isEmpty
            && !apiKey.trimmingCharacters(in: .whitespaces).isEmpty
            && !isConnecting
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    Image(systemName: "waveform")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 76, height: 76)
                        .background(.tint, in: .rect(cornerRadius: 22, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Riffado")
                        .font(.largeTitle.bold())
                    Text("Connect to your server to browse your recordings, summaries and transcripts.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 32)

                VStack(alignment: .leading, spacing: 16) {
                    field("Server address") {
                        TextField("192.168.1.20:3000", text: $server)
                            .keyboardType(.URL)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .focused($focus, equals: .server)
                            .onSubmit { focus = .key }
                    }

                    field("API key") {
                        SecureField("op_...", text: $apiKey)
                            .textContentType(.password)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .focused($focus, equals: .key)
                            .onSubmit(connect)
                    }

                    Text("Create a key with read access in the API keys section of your Riffado settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .transition(.opacity)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }

                Button(action: connect) {
                    ZStack {
                        Text("Connect").opacity(isConnecting ? 0 : 1)
                        if isConnecting { ProgressView() }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(!canSubmit)
                .accessibilityLabel(isConnecting ? "Connecting" : "Connect")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .disabled(isConnecting)
        .animation(.easeOut(duration: 0.2), value: errorMessage)
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            content()
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(.fill.tertiary, in: .rect(cornerRadius: 14, style: .continuous))
        }
    }

    private func connect() {
        guard canSubmit else { return }
        focus = nil
        errorMessage = nil
        isConnecting = true
        Task {
            do {
                try await session.signIn(server: server, apiKey: apiKey)
            } catch {
                errorMessage = error.userMessage
            }
            isConnecting = false
        }
    }
}

#Preview {
    SignInView().environment(SessionStore())
}
