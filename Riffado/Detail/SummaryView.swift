import SwiftUI

struct SummaryView: View {
    let summary: Summary

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let text = summary.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                MarkdownView(text)
            }

            if let points = summary.keyPoints, !points.isEmpty {
                section("Key points", symbol: "list.bullet") {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(.tint).frame(width: 6, height: 6).offset(y: -2).accessibilityHidden(true)
                            Text(point)
                        }
                    }
                }
            }

            if let items = summary.actionItems, !items.isEmpty {
                section("Action items", symbol: "checklist") {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Image(systemName: "circle").foregroundStyle(.tint).accessibilityHidden(true)
                            Text(item)
                        }
                    }
                }
            }

            Text("Written by \(summary.model) via \(summary.provider)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    private func section<Content: View>(_ title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

struct TranscriptView: View {
    let transcript: Transcript

    var body: some View {
        let paragraphs = transcript.text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .lineSpacing(3)
            }

            Text(footnote)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    private var footnote: String {
        var text = "Transcribed by \(transcript.model) via \(transcript.provider)"
        if let language = transcript.language, !language.isEmpty { text += " (\(language))" }
        return text
    }
}
