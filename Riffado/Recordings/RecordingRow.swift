import SwiftUI

struct RecordingRow: View {
    let recording: Recording

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(recording.displayTitle)
                .font(.headline)
                .lineLimit(2)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if recording.hasTranscription || recording.hasSummary {
                HStack(spacing: 6) {
                    if recording.hasTranscription { Badge(title: "Transcript", symbol: "text.alignleft") }
                    if recording.hasSummary { Badge(title: "Summary", symbol: "sparkles") }
                }
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var subtitle: String {
        var parts = [
            recording.recordedAt.formatted(date: .omitted, time: .shortened),
            Formatters.duration(recording.duration),
        ]
        if let device = recording.device?.displayName { parts.append(device) }
        return parts.joined(separator: " \u{00B7} ")
    }

    private var accessibilityLabel: String {
        var parts = [
            recording.displayTitle,
            recording.recordedAt.formatted(date: .abbreviated, time: .shortened),
            Formatters.spokenDuration(recording.duration),
        ]
        if let device = recording.device?.displayName { parts.append(device) }
        if recording.hasTranscription { parts.append("Has transcript") }
        if recording.hasSummary { parts.append("Has summary") }
        return parts.joined(separator: ", ")
    }
}

private struct Badge: View {
    let title: String
    let symbol: String

    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 22

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .imageScale(.small)
                .foregroundStyle(.tint)
            Text(title)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .frame(minHeight: height)
        .background(.tint.opacity(0.14), in: .capsule)
    }
}

#if DEBUG
#Preview {
    List {
        RecordingRow(recording: Fixtures.recordings[0])
        RecordingRow(recording: Fixtures.recordings[3])
    }
}
#endif
