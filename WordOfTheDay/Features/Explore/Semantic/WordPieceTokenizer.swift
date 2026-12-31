import Foundation

/// English uncased BERT WordPiece, with a fixed model-specific vocabulary.
/// Used by the development parity probe; not yet connected to Explore.
struct WordPieceTokenizer {
    struct Encoding: Equatable {
        let tokenIDs: [Int32]
        let attentionMask: [Int32]
    }

    enum TokenizerError: Error {
        case invalidVocabulary, invalidLength
    }

    private let vocabulary: [String: Int32]
    private let unknown: Int32
    private let cls: Int32
    private let sep: Int32
    private let pad: Int32
    private let specialTokens = ["[UNK]", "[SEP]", "[PAD]", "[CLS]", "[MASK]"]
    let sequenceLength: Int

    init(vocabulary: [String: Int32], sequenceLength: Int = 96) throws {
        guard sequenceLength >= 2, sequenceLength <= 512 else {
            throw TokenizerError.invalidLength
        }
        guard let unknown = vocabulary["[UNK]"], let cls = vocabulary["[CLS]"],
              let sep = vocabulary["[SEP]"], let pad = vocabulary["[PAD]"],
              vocabulary["[MASK]"] != nil,
              vocabulary.values.allSatisfy({ $0 >= 0 }),
              Set(vocabulary.values).count == vocabulary.count else {
            throw TokenizerError.invalidVocabulary
        }
        self.vocabulary = vocabulary
        self.sequenceLength = sequenceLength
        self.unknown = unknown
        self.cls = cls
        self.sep = sep
        self.pad = pad
    }

    func encode(_ text: String) -> Encoding {
        var ids = [cls]
        let capacity = sequenceLength - 1 // reserve final SEP
        for token in basicTokens(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            if ids.count >= capacity { break }
            let pieces = specialTokens.contains(token)
                ? [vocabulary[token] ?? unknown] : wordPieces(token)
            ids.append(contentsOf: pieces.prefix(capacity - ids.count))
        }
        ids.append(sep)
        let active = ids.count
        ids.append(contentsOf: repeatElement(pad, count: sequenceLength - active))
        return Encoding(tokenIDs: ids,
                        attentionMask: Array(repeating: 1, count: active)
                         + Array(repeating: 0, count: sequenceLength - active))
    }

    private func basicTokens(_ text: String) -> [String] {
        // Preserve literal special tokens exactly as the reference tokenizer
        // does, before lowercasing/normalizing ordinary text.
        var output: [String] = []
        var ordinary = ""
        var index = text.startIndex
        while index < text.endIndex {
            let suffix = text[index...]
            if let special = specialTokens.first(where: { suffix.hasPrefix($0) }) {
                output.append(contentsOf: splitOrdinary(ordinary))
                ordinary = ""
                output.append(special)
                index = text.index(index, offsetBy: special.count)
            } else {
                ordinary.append(text[index])
                index = text.index(after: index)
            }
        }
        output.append(contentsOf: splitOrdinary(ordinary))
        return output
    }

    private func splitOrdinary(_ input: String) -> [String] {
        var cleaned = ""
        for scalar in input.unicodeScalars {
            let v = scalar.value
            if v == 0 || v == 0xFFFD { continue }
            if v == 9 || v == 10 || v == 13 || scalar.properties.generalCategory == .spaceSeparator {
                cleaned.append(" ")
                continue
            }
            switch scalar.properties.generalCategory {
            case .control, .format: continue
            default: break
            }
            if Self.isChinese(v) {
                cleaned.append(" ")
                cleaned.unicodeScalars.append(scalar)
                cleaned.append(" ")
            } else {
                cleaned.unicodeScalars.append(scalar)
            }
        }
        let normalized = cleaned.lowercased().decomposedStringWithCanonicalMapping
        var tokens: [String] = []
        var current = ""
        for scalar in normalized.unicodeScalars {
            if scalar.properties.generalCategory == .nonspacingMark { continue }
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else if Self.isPunctuation(scalar) {
                if !current.isEmpty { tokens.append(current); current = "" }
                tokens.append(String(scalar))
            } else {
                current.unicodeScalars.append(scalar)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private func wordPieces(_ token: String) -> [Int32] {
        let scalars = Array(token.unicodeScalars)
        guard !scalars.isEmpty, scalars.count <= 100 else { return [unknown] }
        var start = 0
        var result: [Int32] = []
        while start < scalars.count {
            var end = scalars.count
            var match: Int32?
            while end > start {
                let body = String(String.UnicodeScalarView(scalars[start..<end]))
                let piece = start == 0 ? body : "##" + body
                if let id = vocabulary[piece] { match = id; break }
                end -= 1
            }
            guard let match else { return [unknown] }
            result.append(match)
            start = end
        }
        return result
    }

    private static func isPunctuation(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        if (33...47).contains(v) || (58...64).contains(v)
            || (91...96).contains(v) || (123...126).contains(v) { return true }
        switch scalar.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation,
             .closePunctuation, .initialPunctuation, .finalPunctuation,
             .otherPunctuation: return true
        default: return false
        }
    }

    private static func isChinese(_ v: UInt32) -> Bool {
        (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
        || (0x20000...0x2A6DF).contains(v) || (0x2A700...0x2B73F).contains(v)
        || (0x2B740...0x2B81F).contains(v) || (0x2B820...0x2CEAF).contains(v)
        || (0xF900...0xFAFF).contains(v) || (0x2F800...0x2FA1F).contains(v)
    }
}
