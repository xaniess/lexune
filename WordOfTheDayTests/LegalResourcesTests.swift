import Foundation
import XCTest

final class LegalResourcesTests: XCTestCase {
    func test_appBundlesReadableLicenseManifestAndNotices() throws {
        let directory = try XCTUnwrap(Bundle.main.url(forResource: "LegalResources", withExtension: nil))
        let data = try Data(contentsOf: directory.appendingPathComponent("manifest.json"))
        let manifest = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let files = try XCTUnwrap(manifest["files"] as? [String: String])
        XCTAssertEqual(files.count, 23)
        for name in ["ATTRIBUTIONS.txt", "APP-MIT.txt", "CC-BY-SA-4.0.txt", "OEWN-2025-LICENSE.txt",
                     "WNDB-LICENSE.txt", "WORDFREQ-3.1.1-NOTICE.txt", "Apache-2.0.txt", "SEMANTIC-NOTICE.txt"] {
            XCTAssertNotNil(files[name])
        }
        for name in files.keys {
            let text = try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
            XCTAssertFalse(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name)
        }
    }
}
