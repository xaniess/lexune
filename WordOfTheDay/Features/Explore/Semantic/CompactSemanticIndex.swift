import Foundation
import CryptoKit

/// Versioned row-major int8 MiniLM sense index. The database hash and ordered
/// sense identity bind vector rows to the exact generated dictionary snapshot.
struct CompactSemanticIndex {
    enum Failure: Error { case invalidManifest, mismatchedDatabase, invalidIndex, invalidQuery }
    struct Manifest: Decodable {
        let version: Int
        let model: String
        let revision: String
        let sequenceLength: Int
        let dimensions: Int
        let rows: Int
        let databaseSHA256: String
        let rowSHA256: String
        let vectorsSHA256: String
        let scalesSHA256: String
    }

    private let values: Data
    private let inverseNorms: [Float]
    let count: Int
    static let dimensions = 384

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", Int($0)) }.joined()
    }

    init(directory: URL, databaseURL: URL, rows: [ExploreRanking.Match]) throws {
        let manifest = try JSONDecoder().decode(Manifest.self,
            from: Data(contentsOf: directory.appendingPathComponent("index.json")))
        guard manifest.version == 1, manifest.model == "sentence-transformers/all-MiniLM-L6-v2",
              manifest.revision == "1110a243fdf4706b3f48f1d95db1a4f5529b4d41",
              manifest.sequenceLength == 96, manifest.dimensions == Self.dimensions,
              manifest.rows == rows.count, (1...200_000).contains(rows.count)
        else { throw Failure.invalidManifest }
        let database = try Data(contentsOf: databaseURL, options: .mappedIfSafe)
        let identity = rows.map { "\($0.entryID)\t\($0.senseID)\n" }.joined()
        guard Self.sha256(database) == manifest.databaseSHA256,
              Self.sha256(Data(identity.utf8)) == manifest.rowSHA256 else {
            throw Failure.mismatchedDatabase
        }
        let packed = try Data(contentsOf: directory.appendingPathComponent("vectors.int8"),
                              options: .mappedIfSafe)
        let scales = try Data(contentsOf: directory.appendingPathComponent("scales.f32"),
                              options: .mappedIfSafe)
        guard Self.sha256(packed) == manifest.vectorsSHA256,
              Self.sha256(scales) == manifest.scalesSHA256 else { throw Failure.invalidIndex }
        try self.init(packed: packed, scales: scales, count: rows.count)
    }

    /// Positive row scales cancel algebraically in cosine similarity. Keep the
    /// scale payload validated for format compatibility; normalize the int8
    /// rows directly to avoid a full float32 expansion of the corpus.
    init(packed: Data, scales: Data, count: Int) throws {
        guard (1...200_000).contains(count), packed.count == count * Self.dimensions,
              scales.count == count * 4 else { throw Failure.invalidIndex }
        for i in 0..<count {
            let j = i * 4
            let bits = UInt32(scales[j]) | (UInt32(scales[j + 1]) << 8)
                | (UInt32(scales[j + 2]) << 16) | (UInt32(scales[j + 3]) << 24)
            let scale = Float(bitPattern: bits)
            guard scale.isFinite, scale > 0 else { throw Failure.invalidIndex }
        }
        let norms: [Float] = try packed.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let bytes = raw.bindMemory(to: Int8.self)
            var result = [Float](repeating: 0, count: count)
            for row in 0..<count {
                var sum: Float = 0
                let offset = row * Self.dimensions
                for col in 0..<Self.dimensions {
                    let value = bytes[offset + col]
                    guard value != -128 else { throw Failure.invalidIndex }
                    let x = Float(value)
                    sum += x * x
                }
                result[row] = sum > 0 ? 1 / sqrt(sum) : 0
            }
            return result
        }
        self.values = packed
        self.inverseNorms = norms
        self.count = count
    }

    func scores(query: [Float]) throws -> [Float] {
        guard query.count == Self.dimensions, query.allSatisfy({ $0.isFinite })
        else { throw Failure.invalidQuery }
        let norm = sqrt(query.reduce(Float.zero) { $0 + $1 * $1 })
        guard norm.isFinite, norm > 0 else { throw Failure.invalidQuery }
        let normalized = query.map { $0 / norm }
        return try values.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let bytes = raw.bindMemory(to: Int8.self)
            return try normalized.withUnsafeBufferPointer { q in
                var result = [Float](repeating: 0, count: count)
                for row in 0..<count {
                    if row % 256 == 0 { try Task.checkCancellation() }
                    let offset = row * Self.dimensions
                    var dot: Float = 0
                    for col in 0..<Self.dimensions {
                        dot += Float(bytes[offset + col]) * q[col]
                    }
                    result[row] = dot * inverseNorms[row]
                }
                return result
            }
        }
    }
}
