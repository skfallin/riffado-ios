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

    @Test func emptyInputHasNoBlocks() {
        #expect(MarkdownParser.parse("  \n\n").isEmpty)
    }
}
