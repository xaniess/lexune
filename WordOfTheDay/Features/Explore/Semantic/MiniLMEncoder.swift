import Foundation
import CoreML

/// Synchronous offline encoder. Create and use off the main thread; the caller
/// owns cancellation and model lifecycle. No network or app-state access.
final class MiniLMEncoder {
    enum Failure: Error { case invalidShape, invalidEmbedding }
    private let model: MLModel
    private let tokenizer: WordPieceTokenizer

    init(modelURL: URL, vocabularyURL: URL, computeUnits: MLComputeUnits = .cpuOnly) throws {
        let vocabulary = try JSONDecoder().decode([String: Int32].self,
                                                   from: Data(contentsOf: vocabularyURL))
        tokenizer = try WordPieceTokenizer(vocabulary: vocabulary)
        let config = MLModelConfiguration()
        config.computeUnits = computeUnits
        model = try MLModel(contentsOf: modelURL, configuration: config)
    }

    func tokens(_ text: String) -> WordPieceTokenizer.Encoding {
        tokenizer.encode(text)
    }

    private func input(_ values: [Int32]) throws -> MLMultiArray {
        guard values.count == 96 else { throw Failure.invalidShape }
        let array = try MLMultiArray(shape: [1, 96], dataType: .int32)
        for (index, value) in values.enumerated() {
            array[index] = NSNumber(value: value)
        }
        return array
    }

    func encode(_ text: String) throws -> [Float] {
        try Task.checkCancellation()
        let encoding = tokens(text)
        let provider = try MLDictionaryFeatureProvider(dictionary: [
            "input_ids": MLFeatureValue(multiArray: try input(encoding.tokenIDs)),
            "attention_mask": MLFeatureValue(multiArray: try input(encoding.attentionMask))
        ])
        let prediction = try model.prediction(from: provider)
        try Task.checkCancellation()
        guard let result = prediction.featureValue(for: "embedding")?.multiArrayValue,
              result.count == 384 else { throw Failure.invalidShape }
        let values = (0..<384).map { result[$0].floatValue }
        let norm = sqrt(values.reduce(Float.zero) { $0 + $1 * $1 })
        guard values.allSatisfy({ $0.isFinite }), norm.isFinite, norm > 0,
              abs(norm - 1) <= 0.01 else { throw Failure.invalidEmbedding }
        return values
    }
}
