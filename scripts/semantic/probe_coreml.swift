import Foundation
import CoreML

struct Fixture: Decodable {
    let text: String
    let tokenIDs: [Int32]
    let attentionMask: [Int32]
    let embedding: [Float]
}

enum ProbeError: Error {
    case invalidArguments, invalidFixture, invalidPrediction, parityFailed
}

func input(_ values: [Int32]) throws -> MLMultiArray {
    guard values.count == 96 else { throw ProbeError.invalidFixture }
    let array = try MLMultiArray(shape: [1, 96], dataType: .int32)
    for (index, value) in values.enumerated() {
        array[index] = NSNumber(value: value)
    }
    return array
}

func run() throws {
    guard CommandLine.arguments.count == 4 else { throw ProbeError.invalidArguments }
    let modelURL = URL(fileURLWithPath: CommandLine.arguments[1])
    let fixtureURL = URL(fileURLWithPath: CommandLine.arguments[2])
    let outputURL = URL(fileURLWithPath: CommandLine.arguments[3])
    let fixtures = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: fixtureURL))
    guard !fixtures.isEmpty else { throw ProbeError.invalidFixture }
    let config = MLModelConfiguration()
    config.computeUnits = .cpuOnly
    let compiled = try MLModel.compileModel(at: modelURL)
    let model = try MLModel(contentsOf: compiled, configuration: config)
    var similarities: [Double] = []
    var times: [Double] = []
    var maximumError: Double = 0
    var maximumNormError: Double = 0
    for (fixtureIndex, fixture) in fixtures.enumerated() {
        guard fixture.embedding.count == 384 else { throw ProbeError.invalidFixture }
        let provider = try MLDictionaryFeatureProvider(dictionary: [
            "input_ids": MLFeatureValue(multiArray: try input(fixture.tokenIDs)),
            "attention_mask": MLFeatureValue(multiArray: try input(fixture.attentionMask))
        ])
        let start = ProcessInfo.processInfo.systemUptime
        let prediction = try model.prediction(from: provider)
        times.append(ProcessInfo.processInfo.systemUptime - start)
        guard let result = prediction.featureValue(for: "embedding")?.multiArrayValue else {
            print("Missing embedding: available outputs = \(prediction.featureNames.sorted())")
            throw ProbeError.invalidPrediction
        }
        guard result.count == 384 else {
            print("Wrong output shape: \(result.shape), count \(result.count)")
            throw ProbeError.invalidPrediction
        }
        let values = (0..<384).map { result[$0].doubleValue }
        let expected = fixture.embedding.map(Double.init)
        guard values.allSatisfy({ $0.isFinite }) else {
            print("Nonfinite embedding at fixture \(fixtureIndex + 1): \(values.filter { !$0.isFinite }.count) coordinates")
            throw ProbeError.invalidPrediction
        }
        let norm = sqrt(values.reduce(0) { $0 + $1 * $1 })
        let expectedNorm = sqrt(expected.reduce(0) { $0 + $1 * $1 })
        guard norm > 0, expectedNorm > 0 else {
            print("Zero embedding norm at fixture \(fixtureIndex + 1)")
            throw ProbeError.invalidPrediction
        }
        let cosine = zip(values, expected).reduce(0.0) { $0 + $1.0 * $1.1 } / (norm * expectedNorm)
        similarities.append(cosine)
        maximumError = max(maximumError, zip(values, expected).map { abs($0.0 - $0.1) }.max() ?? 0)
        maximumNormError = max(maximumNormError, abs(norm - 1))
    }
    let warm = Array(times.dropFirst()).sorted()
    let summary: [String: Any] = [
        "fixtures": fixtures.count, "minimum_cosine": similarities.min() ?? 0,
        "mean_cosine": similarities.reduce(0, +) / Double(similarities.count),
        "maximum_absolute_error": maximumError,
        "maximum_norm_error": maximumNormError,
        "first_prediction_seconds": times[0],
        "median_warm_prediction_seconds": warm.isEmpty ? times[0] : warm[warm.count / 2],
        "compute_units": "CPU only", "platform": "macOS",
        "tokenizer": "reference token IDs supplied by Python; native tokenization not tested"
    ]
    let data = try JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: outputURL)
    print(String(decoding: data, as: UTF8.self))
    guard (similarities.min() ?? 0) >= 0.9995,
          maximumError <= 0.02, maximumNormError <= 0.01 else { throw ProbeError.parityFailed }
}

do { try run() } catch {
    FileHandle.standardError.write(Data("Core ML parity probe failed: \(error)\n".utf8))
    exit(1)
}
