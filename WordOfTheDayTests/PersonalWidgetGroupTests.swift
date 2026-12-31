import XCTest
@testable import WordOfTheDay

final class PersonalWidgetGroupTests: XCTestCase {
    func testExplicitGroupAndInvalidConfiguration() {
        XCTAssertEqual(AppGroup.resolvedIdentifier("group.example.personal"), "group.example.personal")
        for invalid in [nil, "", "group.", "not-a-group", "group.a/b", "group.a b"] as [String?] {
            XCTAssertEqual(AppGroup.resolvedIdentifier(invalid), AppGroup.defaultIdentifier)
        }
    }

    func testPersonalStoreNamespaceAndMigrationPreserveUnrelatedValues() throws {
        let oldName = "lexune.legacy.test." + UUID().uuidString
        let newName = "lexune.personal.test." + UUID().uuidString
        let old = try XCTUnwrap(UserDefaults(suiteName: oldName))
        let new = try XCTUnwrap(UserDefaults(suiteName: newName))
        defer {
            old.removePersistentDomain(forName: oldName)
            new.removePersistentDomain(forName: newName)
        }
        let source = SharedStore(defaults: old)
        source.starredIDs = [17, 21]
        source.widgetRotationHours = 3
        source.setBand(4, for: .japanese)
        old.set("never copy this", forKey: "unrelated")
        new.set([99], forKey: "starredIDs")
        let personal = SharedStore(defaults: new, keyPrefix: SharedStore.personalKeyPrefix)
        personal.migrateLegacyDefaults(from: old)
        XCTAssertEqual(personal.starredIDs, [17, 21])
        XCTAssertEqual(personal.widgetRotationHours, 3)
        XCTAssertEqual(personal.band(for: .japanese), 4)
        XCTAssertEqual(new.array(forKey: "starredIDs") as? [Int], [99])
        XCTAssertNil(new.object(forKey: SharedStore.personalKeyPrefix + "unrelated"))
        personal.starredIDs = [55]
        personal.migrateLegacyDefaults(from: old)
        XCTAssertEqual(personal.starredIDs, [55])
    }
}
