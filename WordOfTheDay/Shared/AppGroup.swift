import Foundation

/// The App Group both the app and the widget share. Keep this identifier in sync
/// with the `com.apple.security.application-groups` entitlement in project.yml —
/// scripts/check_appgroup_sync.sh (and CI) fail the build if they drift, because
/// a mismatch would silently split the app and widget across two stores.
///
/// Everything stored here is small and on-device: stars, the difficulty band,
/// the theme choice. No account, no server, no analytics.
enum AppGroup {
    static let identifier = "group.studio.lutera.lexune"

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
        return UserDefaults(suiteName: identifier) ?? .standard
    }
}
