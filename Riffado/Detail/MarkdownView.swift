import SwiftUI

struct MarkdownItem: Hashable, Sendable {
    let text: String
    /// nil for a plain bullet, otherwise the checkbox state.
    let checked: Bool?
    /// Nesting depth from the leading whitespace, two spaces or one tab per level.
    var indent = 0
}

enum MarkdownBlock: Hashable, Sendable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case bullets([MarkdownItem])
    case ordered([String])
    case quote(String)
    case rule
}

/// Block parser for the markdown subset the Riffado web app renders in summaries.
/// Inline styling (bold, italic, strike, code, links) is left to AttributedString.
enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var bullets: [MarkdownItem] = []
        var ordered: [String] = []
        var quote: [String] = []

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))); paragraph = [] }
            if !bullets.isEmpty { blocks.append(.bullets(bullets)); bullets = [] }
            if !ordered.isEmpty { blocks.append(.ordered(ordered)); ordered = [] }
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: " "))); quote = [] }
        }

        for rawLine in source.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let leading = rawLine.prefix { $0 == " " || $0 == "\t" }
            let indent = min(leading.reduce(0) { $0 + ($1 == "\t" ? 2 : 1) } / 2, 3)

            if line.isEmpty { flush(); continue }

            if let match = line.wholeMatch(of: /(#{1,6})\s+(.+)/) {
                flush()
                blocks.append(.heading(level: match.1.count, text: String(match.2)))
            } else if line.wholeMatch(of: /(-{3,}|\*{3,}|_{3,})/) != nil {
                flush()
                blocks.append(.rule)
            } else if let match = line.wholeMatch(of: /[-*+]\s+\[([ xX])\]\s+(.*)/) {
                if bullets.isEmpty { flush() }
                bullets.append(MarkdownItem(text: String(match.2), checked: match.1 != " ", indent: indent))
            } else if let match = line.wholeMatch(of: /[-*+]\s+(.*)/) {
                if bullets.isEmpty { flush() }
                bullets.append(MarkdownItem(text: String(match.1), checked: nil, indent: indent))
            } else if let match = line.wholeMatch(of: /\d+[.)]\s+(.*)/) {
                if ordered.isEmpty { flush() }
                ordered.append(String(match.1))
            } else if let match = line.wholeMatch(of: />\s?(.*)/) {
                if quote.isEmpty { flush() }
                quote.append(String(match.1))
            } else {
                if paragraph.isEmpty { flush() }
                paragraph.append(line)
            }
        }
        flush()
        return blocks
    }
}

private final class BlocksBox {
    let blocks: [MarkdownBlock]
    init(_ blocks: [MarkdownBlock]) { self.blocks = blocks }
}

struct BulletMarker: View {
    var body: some View {
        Text("\u{2022}").fontWeight(.bold).foregroundStyle(.tint).accessibilityHidden(true)
    }
}

struct MarkdownView: View {
    nonisolated(unsafe) private static let cache = NSCache<NSString, BlocksBox>()

    let blocks: [MarkdownBlock]

    /// Parsed once per source: the parent re-evaluates this initializer on every update.
    init(_ source: String) {
        let key = source as NSString
        if let hit = Self.cache.object(forKey: key) {
            blocks = hit.blocks
        } else {
            blocks = MarkdownParser.parse(source)
            Self.cache.setObject(BlocksBox(blocks), forKey: key)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(inline(text))
                .font(headingFont(level))
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(inline(text))
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        marker(for: item)
                        Text(inline(item.text))
                    }
                    .padding(.leading, CGFloat(item.indent) * 20)
                }
            }
        case .ordered(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, text in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                        Text(inline(text))
                    }
                }
            }
        case .quote(let text):
            Text(inline(text))
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    Capsule().fill(.tertiary).frame(width: 3)
                }
        case .rule:
            Divider()
        }
    }

    @ViewBuilder
    private func marker(for item: MarkdownItem) -> some View {
        if let checked = item.checked {
            Image(systemName: checked ? "checkmark.square.fill" : "square")
                .foregroundStyle(checked ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .accessibilityLabel(checked ? "Done" : "Not done")
        } else {
            BulletMarker()
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .title2.bold()
        case 2: .title3.bold()
        case 3: .headline
        default: .subheadline.bold()
        }
    }

    private func inline(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
    }
}
