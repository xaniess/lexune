import SwiftUI
import Foundation

struct NotificationSettings: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var scheduler = WordNotifications.shared
    @AppStorage(WordNotifications.enabledKey) private var enabled = false
    @AppStorage(WordNotifications.countKey) private var count = 4
    @AppStorage(WordNotifications.startKey) private var start = 9
    @AppStorage(WordNotifications.endKey) private var end = 21

    var body: some View {
        Section {
            Toggle("Word notifications", isOn: $enabled)
                .onChange(of: enabled) { _, on in scheduler.refresh(model: model, requestPermission: on) }
            if enabled {
                Stepper("\(count) per day", value: $count, in: 1...8)
                Picker("Start", selection: $start) {
                    ForEach(0..<end, id: \.self) { hour in Text(label(hour)).tag(hour) }
                }
                Picker("End", selection: $end) {
                    ForEach((start + 1)...24, id: \.self) { hour in Text(label(hour)).tag(hour) }
                }
                Button("Refresh scheduled words") { scheduler.refresh(model: model) }
                Text(scheduler.status).font(.caption)
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Alerts use unfamiliar words at your current level, in your primary language. The schedule is local and refills when you open lexūne.")
        }
        .onChange(of: count) { _, _ in scheduler.refresh(model: model) }
        .onChange(of: start) { _, _ in scheduler.refresh(model: model) }
        .onChange(of: end) { _, _ in scheduler.refresh(model: model) }
    }

    private func label(_ hour: Int) -> String {
        hour == 24 ? "Midnight" : String(format: "%02d:00", hour)
    }
}
