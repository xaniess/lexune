import XCTest
@testable import WordOfTheDay

final class WordPieceTokenizerTests: XCTestCase {
    private let vocabulary: [String: Int32] = [
        "[PAD]": 0, "[UNK]": 1, "[CLS]": 2, "[SEP]": 3, "[MASK]": 4,
        "cafe": 5, "aporia": 6, "un": 7, "##known": 8, "!": 9,
        "東": 10, "京": 11, "a": 12, "word": 13
    ]

    func testCaseAccentPunctuationAndSubwords() throws {
        let tokenizer = try WordPieceTokenizer(vocabulary: vocabulary, sequenceLength: 10)
        let result = tokenizer.encode("  CAFÉ Aporia unknown!  ")
        XCTAssertEqual(result.tokenIDs, [2, 5, 6, 7, 8, 9, 3, 0, 0, 0])
        XCTAssertEqual(result.attentionMask, [1, 1, 1, 1, 1, 1, 1, 0, 0, 0])
    }

    func testChineseSpecialTokensAndUnknownWholeWord() throws {
        let tokenizer = try WordPieceTokenizer(vocabulary: vocabulary, sequenceLength: 9)
        let result = tokenizer.encode("東京 [MASK] unknownzzz")
        XCTAssertEqual(result.tokenIDs, [2, 10, 11, 4, 1, 3, 0, 0, 0])
        XCTAssertEqual(result.attentionMask, [1, 1, 1, 1, 1, 1, 0, 0, 0])
    }

    func testTruncationAndEmptyInput() throws {
        let tokenizer = try WordPieceTokenizer(vocabulary: vocabulary, sequenceLength: 5)
        XCTAssertEqual(tokenizer.encode("a a a a a").tokenIDs, [2, 12, 12, 12, 3])
        XCTAssertEqual(tokenizer.encode("").attentionMask, [1, 1, 0, 0, 0])
        XCTAssertEqual(tokenizer.encode(String(repeating: "x", count: 101)).tokenIDs,
                       [2, 1, 3, 0, 0])
    }

    func testInvalidConfiguration() {
        XCTAssertThrowsError(try WordPieceTokenizer(vocabulary: [:]))
        XCTAssertThrowsError(try WordPieceTokenizer(vocabulary: vocabulary, sequenceLength: 1))
    }
}
