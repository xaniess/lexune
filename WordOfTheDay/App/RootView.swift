import SwiftUI

/// Onboarding gate + the four-tab shell. Mirrors the family pattern: an
/// `@AppStorage`-style completion flag (here on the shared store) flips between
/// onboarding and the app.
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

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
                        .tabItem { Label("Practice", systemImage: "star.fill") }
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
        .animation(.easeInOut(duration: 0.4), value: model.onboardingComplete)
        .onAppear { TabBarAppearance.apply(theme: model.theme) }
        .onChange(of: model.theme) { _, theme in TabBarAppearance.apply(theme: theme) }
        // Re-sync on foreground: pick up widget-side star changes and refresh the
        // time-based due count (a card may have come due while backgrounded).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshFromStore() }
        }
    }
}
