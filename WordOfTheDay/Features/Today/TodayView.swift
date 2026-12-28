import SwiftUI
import LFWDesignSystem

/// The in-app mirror of the widget: today's word — one page per enabled
/// language — large, in the chosen variable font and palette, with star + a
/// "did you know it?" mark that nudges that language's difficulty band and
/// advances to a fresh word from your level (so a word you already know is never
/// a dead end). The widget keeps showing the canonical word of the day; this
/// "keep going" flow is in-app only.
struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    /// Bumped on each mark tap to fire selection haptics — tactile confirmation
    /// the tap registered even when the day's word doesn't change.
    @State private var markFeedback = 0
    @State private var browseFeedback = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 60
    @ScaledMetric(relativeTo: .title2) private var definitionSize: CGFloat = 24
    private var uiTypeface: LFWTypeface { model.theme.palette.isLexuneEditorial ? .inter : typeface }

    private var typeface: LFWTypeface { model.theme.typeface }
    private var palette: LFWPaletteColors { model.theme.colors }

    /// A deep-linked/widget-focused word, which takes over the whole screen.
    private var focusedWord: Word? {
        model.focusedWordID.flatMap { model.service.word(id: $0) }
    }

    var body: some View {
        ZStack {
            LFWThemedBackground(config: model.theme)
            if let focused = focusedWord {
                content(focused)
            } else if model.displayWords.isEmpty {
                emptyState
            } else if model.displayWords.count == 1 {
                content(model.displayWords[0])
            } else {
                // One page per language; the dots double as the "there's more" cue.
                // Selection lives on the model so a widget tap can front the tapped
                // language (and manual swipes keep it in sync).
                VStack(spacing: 0) {
                    TabView(selection: $model.todayLanguage) {
                        ForEach(model.displayWords, id: \.language) { word in
                            content(word)
                                .tag(word.language)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    languagePager
                }
            }
        }
    }

    /// Reserve real layout space instead of letting UIPageControl overlay the
    /// caption. Individual buttons also provide an accessible alternative to swiping.
    private var languagePager: some View {
        HStack(spacing: 0) {
            ForEach(model.displayWords, id: \.language) { word in
                let selected = model.todayLanguage == word.language
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                        model.todayLanguage = word.language
                    }
                } label: {
                    Capsule()
                        .fill(selected ? palette.primaryText : palette.secondaryText.opacity(0.55))
                        .frame(width: selected ? 20 : 7, height: 7)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show \(word.language.displayName)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("discover-page-\(word.language.rawValue)")
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.todayLanguage)
    }

    private func eyebrow(_ word: Word) -> String {
        if model.focusedWordID != nil { return model.isStarred(word.id) ? "SAVED WORD" : "DISCOVERED WORD" }
        let stem = model.isExploring(word.language) ? "ANOTHER WORD" : "WORD OF THE DAY"
        guard model.enabledLanguages.count > 1 else { return stem }
        return "\(stem) · \(word.language.displayName.uppercased())"
    }

    /// Shown when Today isn't on the canonical daily word: a deep-linked saved
    /// word, or a word reached via the in-app "keep going" flow. Both return to
    /// today's word.
    @ViewBuilder
    private func backToTodayButton(_ word: Word) -> some View {
        if model.focusedWordID != nil {
            todayButton { model.focusedWordID = nil }
        } else if model.isExploring(word.language) {
            todayButton { model.backToToday(word.language) }
        }
    }

    private func todayButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label("Today", systemImage: "arrow.uturn.backward")
                .font(LFWTypography.font(.uiBody, typeface: uiTypeface, size: 13))
        }
        .tint(palette.accent)
    }

    private func content(_ word: Word) -> some View {
        GeometryReader { geometry in
            if dynamicTypeSize.isAccessibilitySize || geometry.size.height < 490 {
                // A real scrolling fallback avoids trapping large text behind controls.
                // Previous/Next remain available when the vertical gesture belongs to scrolling.
                ScrollView {
                    readingLayout(word, fill: false)
                        .frame(minHeight: geometry.size.height)
                }
            } else {
                readingLayout(word, fill: true)
                    .contentShape(Rectangle())
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 36).onEnded { gesture in
                            guard model.focusedWordID == nil else { return }
                            let x = gesture.translation.width
                            let y = gesture.translation.height
                            guard abs(y) > 55, abs(y) > abs(x) * 1.5 else { return }
                            if y < 0, model.canGoForward(word.language) {
                                browseFeedback += 1
                                model.nextDiscovery(from: word)
                            } else if y > 0, model.canGoBack(word.language) {
                                browseFeedback += 1
                                model.previousDiscovery(from: word)
                            }
                        }
                    )
            }
        }
    }

    private func readingLayout(_ word: Word, fill: Bool) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Text("lexūne")
                    .font(LFWTypography.font(.uiTitle, typeface: typeface, size: 27, weight: 400))
                    .foregroundStyle(palette.accent)
                    .accessibilityLabel("lexūne")
                Spacer(minLength: 8)
                HStack(spacing: 0) {
                    speakButton(word)
                    CollectionActions(word: .init(id: word.id, headword: word.word), embedded: true)
                }
                .modifier(LexuneActionCluster())
            }
            if fill { Spacer(minLength: 12) }
            ZStack {
            VStack(spacing: 12) {
                Text(eyebrow(word))
                    .font(LFWTypography.font(.eyebrow, typeface: uiTypeface, weight: 500))
                    .kerning(1.5)
                    .foregroundStyle(palette.accent)
                    .multilineTextAlignment(.center)
                HeroWordView(word: word.word, typeface: typeface, color: palette.primaryText,
                             size: min(heroSize, 104), animateOnAppear: !reduceMotion,
                             wraps: dynamicTypeSize.isAccessibilitySize,
                             settledWeight: model.theme.palette.isLexuneEditorial ? 400 : 560)
                    .frame(maxWidth: .infinity)
                if let reading = word.displayReading {
                    Text(reading)
                        .font(LFWTypography.font(.uiTitle, typeface: typeface, size: 20))
                        .foregroundStyle(palette.secondaryText)
                }
                if let romaji = word.romaji {
                    Text(romaji)
                        .font(LFWTypography.font(.uiBody, typeface: uiTypeface, size: 16))
                        .foregroundStyle(palette.secondaryText)
                }
                Text(word.partOfSpeechLabel)
                    .font(LFWTypography.font(.partOfSpeech, typeface: typeface, size: 17, weight: 400))
                    .italic()
                    .foregroundStyle(palette.accent)
                Text(word.definition)
                    .font(LFWTypography.font(.definition, typeface: typeface, size: definitionSize))
                    .foregroundStyle(palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .id(word.id)
            .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 7)))
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: word.id)
            backToTodayButton(word)
            if fill { Spacer(minLength: 12) }
            if model.focusedWordID == nil {
                discoveryControls(word)
            }
            knowControls(word, advances: model.focusedWordID == nil)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil)
    }

    private func discoveryControls(_ word: Word) -> some View {
        HStack {
            Button {
                browseFeedback += 1
                model.previousDiscovery(from: word)
            } label: {
                Label("Previous", systemImage: "chevron.up")
                    .frame(minHeight: 44)
            }
            .disabled(!model.canGoBack(word.language))
            Spacer()
            if model.canGoForward(word.language) {
                Button {
                    browseFeedback += 1
                    model.nextDiscovery(from: word)
                } label: {
                    Label("Next word", systemImage: "chevron.down")
                        .frame(minHeight: 44)
                }
            } else {
                Button {
                    browseFeedback += 1
                    model.restartDiscovery(from: word)
                } label: {
                    Label("New pass", systemImage: "arrow.clockwise")
                        .frame(minHeight: 44)
                }
            }
        }
        .font(LFWTypography.font(.uiBody, typeface: uiTypeface, size: 15))
        .tint(palette.accent)
        .sensoryFeedback(.selection, trigger: browseFeedback)
    }

    private func speakButton(_ word: Word) -> some View {
        let speaking = model.speakingWordID == word.id
        return Button {
            model.speak(word)
        } label: {
            Image(systemName: speaking ? "speaker.wave.2.fill" : "speaker.wave.2")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(speaking ? palette.accent : palette.secondaryText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(speaking ? "Stop pronunciation" : "Pronounce \(word.word)")
    }

    private func knowControls(_ word: Word, advances: Bool) -> some View {
        // In the daily / "keep going" flow, assessing advances to a fresh word from
        // your band, so a word you already know is never a dead end. The recorded
        // mark also drives an answered state, which is what shows through at the
        // edges: the caught-up case, the saved-word view, or returning to an
        // already-marked daily word — where the word doesn't advance.
        let mark = model.markState(for: word.id)
        let caughtUp = advances && model.isCaughtUp(word.language)
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    recordAssessment(word, known: false, advances: advances)
                } label: {
                    markLabel("New to me", systemImage: "arrow.down", selected: mark == false)
                }
                .buttonStyle(.themedCTA(palette: palette, filled: mark == false, accentFilled: model.theme.palette.isLexuneEditorial))

                Button {
                    recordAssessment(word, known: true, advances: advances)
                } label: {
                    markLabel("I know this", systemImage: "checkmark", selected: mark == true)
                }
                // Neither assessment is emphasized until explicitly selected.
                .buttonStyle(.themedCTA(palette: palette, filled: mark == true, accentFilled: model.theme.palette.isLexuneEditorial))
            }

            // Always present (fixed height, no layout jump) so every tap is
            // acknowledged — the next word, or a note when the band is exhausted.
            Text(caption(mark: mark, caughtUp: caughtUp, advances: advances))
                .font(LFWTypography.font(.uiBody, typeface: uiTypeface, size: 12))
                .foregroundStyle(caughtUp || mark != nil ? palette.accent : palette.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("discover-assessment-caption")
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: mark)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: caughtUp)
        }
        .font(LFWTypography.font(.uiBody, typeface: uiTypeface, size: 15))
        .sensoryFeedback(.selection, trigger: markFeedback)
    }

    private func recordAssessment(_ word: Word, known: Bool, advances: Bool) {
        markFeedback += 1
        if advances {
            model.assess(word, known: known)
        } else {
            model.mark(word, known: known)
        }
    }

    private func markLabel(_ title: String, systemImage: String, selected: Bool) -> some View {
        // A filled check-circle marks the chosen answer; combined with the caption
        // it reads as "this is what you picked" without hiding the other option.
        Label(title, systemImage: selected ? "checkmark.circle.fill" : systemImage)
    }

    private func caption(mark: Bool?, caughtUp: Bool, advances: Bool) -> String {
        if caughtUp {
            return "You reached the end of this pass. Start another, or change your level in Settings."
        }
        switch mark {
        case .some(true):  return "Marked as known. We'll adjust your level."
        case .some(false): return "New one for you. Saved to your collections."
        case .none:
            return advances
                ? "Browse freely, or tell lexūne what you already know."
                : "Did you already know this word?"
        }
    }

    private var emptyState: some View {
        // Shared family empty state instead of a system ContentUnavailableView stub;
        // the glyph takes the active palette's accent so it still themes.
        LFWEmptyState(
            symbol: "character.book.closed",
            title: "No words yet",
            message: "The word list couldn't be loaded. Reopen the app to try again.",
            accent: palette.accent
        )
    }
}
