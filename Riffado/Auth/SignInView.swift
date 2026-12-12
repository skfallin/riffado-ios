import SwiftUI

struct SignInView: View {
    private enum Field { case server, key }

    @Environment(SessionStore.self) private var session
    @State private var server = ""
    @State private var apiKey = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?
    @State private var confirmInsecure = false
    @FocusState private var focus: Field?

    private var canSubmit: Bool {
        !server.trimmingCharacters(in: .whitespaces).isEmpty
            && !apiKey.trimmingCharacters(in: .whitespaces).isEmpty
            && !isConnecting
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                form
                    .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .scrollDismissesKeyboard(.interactively)
        .disabled(isConnecting)
        .animation(.easeOut(duration: 0.2), value: errorMessage)
        .onChange(of: errorMessage) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
        .confirmationDialog("Connect without encryption?", isPresented: $confirmInsecure, titleVisibility: .visible) {
            Button("Connect anyway", role: .destructive, action: submit)
        } message: {
            Text("This address uses plain HTTP and is not on your local network. Your API key and recordings can be read by anyone between this iPhone and the server.")
        }
    }

    private var form: some View {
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
                            .accessibilityLabel("Server address")
                    }

                    field("API key") {
                        SecureField("op_...", text: $apiKey)
                            .textContentType(.password)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .focused($focus, equals: .key)
                            .onSubmit(connect)
                            .accessibilityLabel("API key")
                    }

                    Text("Create a key with read access in the API keys section of your Riffado settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .transition(.opacity)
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
            .padding(.vertical, 32)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            content()
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(.fill.secondary, in: .rect(cornerRadius: 14, style: .continuous))
        }
    }

    private func connect() {
        guard canSubmit else { return }
        focus = nil
        errorMessage = nil
        do {
            if ServerURL.sendsKeyInClear(try ServerURL.normalize(server)) {
                confirmInsecure = true
                return
            }
        } catch {
            errorMessage = error.userMessage
            return
        }
        submit()
    }

    private func submit() {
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
