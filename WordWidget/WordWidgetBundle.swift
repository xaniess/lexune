import WidgetKit
import SwiftUI

/// Temporary, deliberately independent physical-device probes for 0.0.8.
/// They run in the same signed extension as the normal word widget but avoid
/// its AppIntent configuration and custom view.
@main
struct WordWidgetBundle: WidgetBundle {
    var body: some Widget {
        WordWidget()
        RuntimeCheckWidget()
        StorageCheckWidget()
        WordsCheckWidget()
    }
}

private enum DiagnosticStage {
    case runtime, storage, words

    var kind: String {
        switch self {
        case .runtime: return "LexuneDiagnosticRuntime"
        case .storage: return "LexuneDiagnosticStorage"
        case .words: return "LexuneDiagnosticWords"
        }
    }

    var title: String {
        switch self {
        case .runtime: return "1. WidgetKit check"
        case .storage: return "2. App Group check"
        case .words: return "3. Word pipeline check"
        }
    }
}

private struct DiagnosticEntry: TimelineEntry {
    let date: Date
    let headline: String
    let detail: String
    let isLive: Bool
}

private struct DiagnosticProvider: TimelineProvider {
    let stage: DiagnosticStage

    func placeholder(in context: Context) -> DiagnosticEntry {
        DiagnosticEntry(date: Date(), headline: "Waiting for timeline",
                        detail: "Add this widget to run the check.", isLive: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DiagnosticEntry) -> Void) {
        // Do not run the test or load the corpus in the gallery.
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DiagnosticEntry>) -> Void) {
        let now = Date()
        let entry = liveEntry(at: now)
        completion(Timeline(entries: [entry], policy: .after(now.addingTimeInterval(900))))
    }

    private func liveEntry(at date: Date) -> DiagnosticEntry {
        switch stage {
        case .runtime:
            // No app group, corpus, preferences, custom fonts, or AppIntents.
            return DiagnosticEntry(date: date, headline: "WidgetKit OK",
                                   detail: "Live timeline received.", isLive: true)
        case .storage:
            // Do not read defaults or load the corpus. Probe container access
            // in the extension process; never display the personal identifier.
            let available = AppGroup.isAvailable
            let configuration = AppGroup.isPersonalGroup ? "Personal group" : "Default group"
            return DiagnosticEntry(date: date,
                                   headline: available ? "App Group OK" : "App Group unavailable",
                                   detail: configuration, isLive: true)
        case .words:
            // Use the actual timeline plan, shared store and bundled corpus,
            // but render plain system text rather than the real widget UI.
            let store = SharedStore.shared
            let service = DailyWordService(library: .load(bundles: [.main]))
            let plan = WidgetTimelinePlan(service: service, store: store,
                                          language: store.primaryLanguage, now: date)
            if let first = plan.words.first, let word = first {
                return DiagnosticEntry(date: date, headline: word.word,
                                       detail: "Word pipeline OK", isLive: true)
            }
            return DiagnosticEntry(date: date, headline: "No word",
                                   detail: "Timeline ran; corpus returned no word.", isLive: true)
        }
    }
}

// Widget requires init(). Each diagnostic has a fixed stage and a distinct
// kind, so no instance configuration is needed to construct it.
private struct RuntimeCheckWidget: Widget {
    var body: some WidgetConfiguration {
        diagnosticConfiguration(for: .runtime)
    }
}

private struct StorageCheckWidget: Widget {
    var body: some WidgetConfiguration {
        diagnosticConfiguration(for: .storage)
    }
}

private struct WordsCheckWidget: Widget {
    var body: some WidgetConfiguration {
        diagnosticConfiguration(for: .words)
    }
}

@MainActor
private func diagnosticConfiguration(for stage: DiagnosticStage) -> some WidgetConfiguration {
    StaticConfiguration(kind: stage.kind, provider: DiagnosticProvider(stage: stage)) { entry in
        VStack(alignment: .leading, spacing: 6) {
            Text(stage.title).font(.caption2)
            Text(entry.headline).font(.headline)
            Text(entry.detail).font(.caption)
            if entry.isLive {
                Text(entry.date, style: .time).font(.caption2)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.black }
    }
    .configurationDisplayName(stage.title)
    .description("Temporary diagnostic for the device preview.")
    .supportedFamilies([.systemSmall, .systemMedium])
}
