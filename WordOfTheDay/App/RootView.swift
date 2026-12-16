import SwiftUI

/// Onboarding gate + the four-tab shell. Mirrors the family pattern: an
/// `@AppStorage`-style completion flag (here on the shared store) flips between
/// onboarding and the app.
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    private func applyLegacyTabAppearance() {
        if #available(iOS 26.0, *) {
            // Let the system own the floating Liquid Glass tab bar.
        } else {
            TabBarAppearance.apply(theme: model.theme)
        }
    }

    var body: some View {
        Group {
            if model.onboardingComplete {
                TabView(selection: $model.selectedTab) {
                    TodayView()
                        .tabItem { Label("Discover", systemImage: "sun.max.fill") }
                        .tag(AppModel.Tab.today)
                    ExploreView()
                        .tabItem { Label("Explore", systemImage: "book") }
                        .tag(AppModel.Tab.lexicon)
                    PracticeView()
                        .tabItem { Label("Collections", systemImage: "bookmark") }
                        .tag(AppModel.Tab.practice)
                    SettingsView()
                        .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
                        .tag(AppModel.Tab.settings)
                }
                .tint(model.theme.colors.accent)
            } else {
                OnboardingView()
            }
        }
        // The presenter must outlive Discover's compact/regular layout switch
        // when keyboard focus changes the available geometry.
        .sheet(item: $model.filingWord) { word in
            CollectionFilingSheet(word: word)
                .environmentObject(model)
                .presentationDetents([.medium, .large])
        }
        .animation(.easeInOut(duration: 0.4), value: model.onboardingComplete)
        .onAppear { applyLegacyTabAppearance() }
        .onChange(of: model.theme) { _, _ in applyLegacyTabAppearance() }
        // Re-sync on foreground: pick up widget-side star changes and refresh the
        // time-based due count (a card may have come due while backgrounded).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshFromStore() }
        }
    }
}
