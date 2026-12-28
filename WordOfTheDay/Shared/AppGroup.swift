import Foundation

/// The App Group both the app and the widget share. Keep this identifier in sync
/// with the `com.apple.security.application-groups` entitlement in project.yml —
/// scripts/check_appgroup_sync.sh (and CI) fail the build if they drift, because
/// a mismatch would silently split the app and widget across two stores.
///
/// Everything stored here is small and on-device: stars, the difficulty band,
/// the theme choice. No account, no server, no analytics.
enum AppGroup {
    static let defaultIdentifier = "group.studio.lutera.lexune"
    static let configurationKey = "LexuneAppGroup"

    /// The two built Info.plists carry the same value. Normal builds use the
    /// registered production group; a personal, re-signed preview can choose
    /// an explicitly authorized group without rebuilding or changing public source.
    static let identifier = resolvedIdentifier(Bundle.main.object(forInfoDictionaryKey: configurationKey) as? String)

    static func resolvedIdentifier(_ candidate: String?) -> String {
        guard let candidate, candidate.hasPrefix("group."), candidate.count > 6,
              candidate.utf8.allSatisfy({ byte in
                  (65...90).contains(byte) || (97...122).contains(byte) ||
                  (48...57).contains(byte) || [45, 46, 95].contains(byte)
              }) else { return defaultIdentifier }
        return candidate
    }

    static var isPersonalGroup: Bool { identifier != defaultIdentifier }

    /// Constructing UserDefaults(suiteName:) alone does not prove provisioning.
    /// The installed executable must also be able to open the actual container.
    static var isAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
    }

    /// Missing entitlements are possible when re-signing a device preview.
    /// Never crash WidgetKit or prevent it rendering a word: use isolated local
    /// defaults and expose the lack of sharing in the app's Settings.
    static var defaults: UserDefaults {
        if !isAvailable {
            NSLog("[Lexune] App Group %@ unavailable; widget sharing is disabled.", identifier)
        }
        // Keep the previous suite even if the signer has isolated it, so an
        // update does not silently discard existing bookmarks/preferences.
        let suite = isPersonalGroup && !isAvailable ? defaultIdentifier : identifier
        return UserDefaults(suiteName: suite) ?? .standard
    }
}
