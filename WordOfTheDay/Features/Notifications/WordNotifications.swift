import Foundation
import UserNotifications
import SwiftUI
import UIKit

/// Local notifications only. The scheduler never requests permission on launch.
@MainActor
final class WordNotifications: ObservableObject {
    static let shared = WordNotifications()
    static let enabledKey = "lexune.notifications.enabled"
    static let countKey = "lexune.notifications.count"
    static let startKey = "lexune.notifications.start"
    static let endKey = "lexune.notifications.end"
    private let prefix = "lexune.word."
    private var work: Task<Void, Never>?
    @Published private(set) var status = "Off"

    func refresh(model: AppModel, requestPermission: Bool = false) {
        let previous = work
        previous?.cancel()
        work = Task {
            // Serialize writes so an old task cannot add alerts after a newer
            // task has removed them (e.g. when the user switches notifications off).
            await previous?.value
            guard !Task.isCancelled else { return }
            await rebuild(model: model, requestPermission: requestPermission)
        }
    }

    private func rebuild(model: AppModel, requestPermission: Bool) async {
        let center = UNUserNotificationCenter.current()
        let prefs = UserDefaults.standard
        let old = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers:
            old.filter { $0.identifier.hasPrefix(prefix) }.map(\.identifier))
        guard prefs.bool(forKey: Self.enabledKey) else { status = "Off"; return }

        do {
            if requestPermission {
                let settings = await center.notificationSettings()
                if settings.authorizationStatus == .notDetermined {
                    _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                }
            }
            let settings = await center.notificationSettings()
            guard !Task.isCancelled else { return }
            guard [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus) else {
                status = "Notifications not permitted. Check iOS Settings."
                return
            }
            let plan = NotificationPlan(
                count: prefs.object(forKey: Self.countKey) as? Int ?? 4,
                startHour: prefs.object(forKey: Self.startKey) as? Int ?? 9,
                endHour: prefs.object(forKey: Self.endKey) as? Int ?? 21)
            let now = Date()
            let language = model.store.primaryLanguage
            let known = Set(model.store.difficultyMarks.compactMap { $0.value ? $0.key : nil })
            let pool = model.service.selector.eligible(
                in: model.service.library.corpus(for: language).words,
                band: model.store.band(for: language)).filter { !known.contains($0.id) }
            guard !pool.isEmpty else { status = "No unfamiliar words at this level."; return }
            let order = pool.sorted { $0.id < $1.id }
                .seededShuffled(seed: model.store.installSalt ^ 0x4C45_5855_4E45_0002)
            // Leave room for other local notifications and never remove their requests.
            let capacity = min(NotificationPlan.limit, max(0, 64 - old.filter {
                !$0.identifier.hasPrefix(prefix)
            }.count))
            var added = 0
            for slot in plan.upcoming(after: now, installDate: model.store.installDate, limit: capacity) {
                guard !Task.isCancelled else { return }
                let word = order[slot.index % order.count]
                let content = UNMutableNotificationContent()
                content.title = word.word
                content.body = word.definition
                content.sound = .default
                content.userInfo = ["lexuneWordID": word.id]
                let components = plan.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: slot.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let id = prefix + String(Int(slot.date.timeIntervalSince1970))
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                added += 1
            }
            status = "\(added) words scheduled. Open lexūne periodically to refill."
        } catch {
            status = "Scheduling failed: \(error.localizedDescription)"
        }
    }
}

/// Keeps a tapped word until SwiftUI has a chance to route it, including cold starts.
final class LexuneNotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var tappedWordID: Int?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.content.userInfo["lexuneWordID"] as? Int
        DispatchQueue.main.async {
            if let id { self.tappedWordID = id }
            completionHandler()
        }
    }
}
