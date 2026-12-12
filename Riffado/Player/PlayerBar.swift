import SwiftUI

/// Floating transport for the detail screen. Glass lives here, on the control layer only.
struct PlayerBar: View {
    let recording: Recording
    let api: any RecordingsAPI

    @Environment(AudioPlayer.self) private var player
    @State private var scrubValue: Double?

    private var track: AudioPlayer.Track {
        .init(id: recording.id, title: recording.title, subtitle: recording.device?.displayName, duration: recording.duration)
    }

    private var isCurrent: Bool { player.current?.id == recording.id }
    private var position: Double { scrubValue ?? (isCurrent ? player.currentTime : 0) }
    private var total: Double { max(isCurrent ? player.duration : recording.duration, 1) }
    private var isPlaying: Bool { isCurrent && player.isPlaying }
    private var isLoading: Bool { isCurrent && player.isLoading }

    var body: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 12) {
                if isCurrent, let message = player.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .glassEffect(.regular, in: .capsule)
                }

                scrubber
                controls
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, Color(.systemBackground)], startPoint: .top, endPoint: .center)
                .padding(.top, -24)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var scrubber: some View {
        HStack(spacing: 10) {
            Text(Formatters.clock(position))
                .monospacedDigit()
                .frame(minWidth: 44, alignment: .trailing)
            Slider(
                value: Binding(get: { min(position, total) }, set: { scrubValue = $0 }),
                in: 0...total
            ) { editing in
                guard !editing, let value = scrubValue else { return }
                scrubValue = nil
                if isCurrent { player.seek(to: value) }
            }
            .disabled(!isCurrent || isLoading)
            .accessibilityLabel("Playback position")
            .accessibilityValue("\(Formatters.spokenDuration(position)) of \(Formatters.spokenDuration(total))")
            Text("-" + Formatters.clock(max(total - position, 0)))
                .monospacedDigit()
                .frame(minWidth: 44, alignment: .leading)
        }
        .font(.footnote)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
    }

    private var controls: some View {
        HStack(spacing: 14) {
            Button { player.skip(by: -15) } label: {
                Image(systemName: "gobackward.15").font(.title3).frame(width: 36, height: 36)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .disabled(!isCurrent)
            .accessibilityLabel("Back 15 seconds")

            Button { player.toggle(track: track, api: api) } label: {
                ZStack {
                    if isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(.title2)
                    }
                }
                .frame(width: 48, height: 48)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .disabled(isLoading)
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            .sensoryFeedback(.selection, trigger: isPlaying)

            Button { player.skip(by: 15) } label: {
                Image(systemName: "goforward.15").font(.title3).frame(width: 36, height: 36)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .disabled(!isCurrent)
            .accessibilityLabel("Forward 15 seconds")
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) {
            Menu {
                Picker("Speed", selection: Binding(get: { player.rate }, set: { player.setRate($0) })) {
                    ForEach(AudioPlayer.rates, id: \.self) { rate in
                        Text(rateLabel(rate)).tag(rate)
                    }
                }
            } label: {
                Text(rateLabel(player.rate))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 40, minHeight: 28)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Playback speed")
            .accessibilityValue(rateLabel(player.rate))
        }
    }

    private func rateLabel(_ rate: Float) -> String {
        (rate == rate.rounded() ? String(Int(rate)) : String(format: "%g", rate)) + "\u{00D7}"
    }
}

/// Compact transport shown above the tab bar while something plays elsewhere.
struct MiniPlayer: View {
    @Environment(AudioPlayer.self) private var player
    let open: (String) -> Void

    var body: some View {
        if let track = player.current {
            HStack(spacing: 12) {
                Button { open(track.id) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(Formatters.clock(player.currentTime) + " / " + Formatters.clock(max(player.duration, track.duration)))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Now playing: \(track.title)")
                .accessibilityHint("Opens the recording")

                Button { player.skip(by: -15) } label: { Image(systemName: "gobackward.15") }
                    .accessibilityLabel("Back 15 seconds")
                Button { player.isPlaying ? player.pause() : player.resume() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .frame(width: 28)
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button { player.skip(by: 15) } label: { Image(systemName: "goforward.15") }
                    .accessibilityLabel("Forward 15 seconds")
            }
            .padding(.horizontal, 16)
            .font(.title3)
            .foregroundStyle(.primary)
        }
    }
}
