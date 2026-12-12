import Testing
@testable import Riffado

@Suite struct MarkdownTests {
    @Test func parsesBlocks() {
        let blocks = MarkdownParser.parse("""
        ## Title

        Some text

        - one
        - two

        1. first
        2. second

        > quoted
        """)
        #expect(blocks.count == 5)
    }

    @Test func nestedBulletsKeepTheirDepth() {
        let blocks = MarkdownParser.parse("- top\n  - child\n    - grandchild")
        guard case .bullets(let items) = blocks.first else {
            Issue.record("expected bullets")
            return
        }
        #expect(items.map(\.indent) == [0, 1, 2])
    }

    @Test func chunkerSplitsLongParagraphsAtSentences() {
        let sentence = "Start " + String(repeating: "word ", count: 19) + "end. "
        let text = String(repeating: sentence, count: 20) + "\nShort line"
        let chunks = TranscriptChunker.chunks(text, limit: 700)
        #expect(chunks.count > 2)
        #expect(chunks.dropLast().allSatisfy { $0.count <= 700 && $0.hasSuffix("end.") })
        #expect(chunks.last == "Short line")
    }

    @Test func emptyInputHasNoBlocks() {
        #expect(MarkdownParser.parse("  \n\n").isEmpty)
    }
}
