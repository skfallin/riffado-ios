import SwiftUI

struct SummaryView: View {
    let summary: Summary

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let text = summary.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                MarkdownView(text)
            }

            if let points = summary.keyPoints, !points.isEmpty {
                section("Key points") {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            BulletMarker()
                            Text(point)
                        }
                    }
                }
            }

            if let items = summary.actionItems, !items.isEmpty {
                section("Action items") {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "square").foregroundStyle(.secondary).accessibilityHidden(true)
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

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title3.bold())
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

struct TranscriptView: View {
    let transcript: Transcript
    private let chunks: [String]

    init(transcript: Transcript) {
        self.transcript = transcript
        chunks = TranscriptChunker.chunks(transcript.text)
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(Array(chunks.enumerated()), id: \.offset) { _, chunk in
                Text(chunk)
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

/// Splits a transcript into lines, then breaks long lines at sentence boundaries so lazy rendering stays cheap.
enum TranscriptChunker {
    static func chunks(_ text: String, limit: Int = 700) -> [String] {
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let paragraph = line.trimmingCharacters(in: .whitespaces)
            if paragraph.isEmpty { continue }
            guard paragraph.count > limit else { result.append(paragraph); continue }

            var current = ""
            paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: .bySentences) { sentence, _, _, _ in
                guard let sentence else { return }
                if !current.isEmpty, current.count + sentence.count > limit {
                    result.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                }
                current += sentence
            }
            let rest = current.trimmingCharacters(in: .whitespaces)
            if !rest.isEmpty { result.append(rest) }
        }
        return result
    }
}
