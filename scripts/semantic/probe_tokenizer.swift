import Foundation

struct TokenFixture: Decodable {
    let text: String
    let tokenIDs: [Int32]
    let attentionMask: [Int32]
}

@main
struct TokenizerProbe {
    static func main() throws {
        guard CommandLine.arguments.count == 4 else {
            throw WordPieceTokenizer.TokenizerError.invalidVocabulary
        }
        let vocabulary = try JSONDecoder().decode([String: Int32].self,
            from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
        let fixtures = try JSONDecoder().decode([TokenFixture].self,
            from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2])))
        let tokenizer = try WordPieceTokenizer(vocabulary: vocabulary)
        guard !fixtures.isEmpty else { throw WordPieceTokenizer.TokenizerError.invalidVocabulary }
        var mismatches: [Int] = []
        for (index, fixture) in fixtures.enumerated() {
            let result = tokenizer.encode(fixture.text)
            if result.tokenIDs != fixture.tokenIDs || result.attentionMask != fixture.attentionMask {
                mismatches.append(index + 1)
                print("Token or mask mismatch in fixture \(index + 1)")
            }
        }
        let metrics: [String: Any] = [
            "fixtures": fixtures.count, "exact_matches": fixtures.count - mismatches.count,
            "mismatch_fixture_ids": mismatches,
            "sequence_length": tokenizer.sequenceLength
        ]
        let bytes = try JSONSerialization.data(withJSONObject: metrics, options: [.prettyPrinted, .sortedKeys])
        try bytes.write(to: URL(fileURLWithPath: CommandLine.arguments[3]))
        print(String(decoding: bytes, as: UTF8.self))
        if !mismatches.isEmpty { exit(1) }
    }
}
