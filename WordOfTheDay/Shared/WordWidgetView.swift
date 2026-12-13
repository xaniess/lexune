import WidgetKit
import SwiftUI
import AppIntents
import LFWDesignSystem

/// Renders an entry across all supported families. Home Screen families use the
/// full themed presentation (background, variable hero type, optional surface card);
/// lock-screen accessories stay compact but still use the user's typeface.
///
/// The look is driven by the user's `WidgetPreferences`: background style, layout
/// style, and detail level, on top of the `LFWThemeConfig` (typeface + palette).
struct WordWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry
    /// When set (Settings preview), render as this Home Screen size regardless of environment.
    var forcedFamily: WidgetLayoutSize? = nil
    /// Settings preview shows a static star; the widget uses an interactive intent button.
    var interactiveStar: Bool = true

    private var typeface: LFWTypeface { entry.theme.typeface }
    private var palette: LFWPaletteColors { entry.theme.colors }
    private var detail: WidgetDetailLevel { entry.widgetPreferences.detailLevel }
    private var layout: WidgetLayoutStyle { entry.widgetPreferences.layoutStyle }

    var body: some View {
        if let word = entry.word {
            if let forcedFamily {
                homeScreen(word, size: forcedFamily)
            } else {
                switch family {
                case .accessoryInline:
                    accessoryInline(word)
                case .accessoryRectangular:
                    accessoryRectangular(word)
                case .systemSmall:
                    homeScreen(word, size: .small)
                case .systemLarge:
                    homeScreen(word, size: .large)
                default:
                    if #available(iOSApplicationExtension 17.0, *), family == .systemExtraLarge {
                        homeScreen(word, size: .extraLarge)
                    } else {
                        homeScreen(word, size: .medium)
                    }
                }
            }
        } else {
            Text("Open lexūne")
                .font(LFWTypography.font(.uiBody, typeface: typeface, size: 13))
                .foregroundStyle(palette.secondaryText)
        }
    }

    // MARK: Home Screen

    @ViewBuilder
    private func homeScreen(_ word: Word, size: WidgetLayoutSize) -> some View {
        Group {
            if layout == .minimal {
                minimalBody(word, size: size)
            } else {
                framedBody(word, size: size, centered: layout.isCentered)
            }
        }
        .widgetURL(deepLink(word))
    }

    /// Editorial (left) and Centered layouts: eyebrow + star header, hero, part of
    /// speech, definition, on a translucent surface card.
    private func framedBody(_ word: Word, size: WidgetLayoutSize, centered: Bool) -> some View {
        let heroSize = heroSize(size, minimal: false)
        let defSize: CGFloat = size == .extraLarge ? 19 : (size == .large ? 17 : 15)
        let defLines = detail.definitionLines(family: size)
        let padding: CGFloat = size == .small ? 14 : 16
        let elementAlignment: Alignment = centered ? .center : .leading
        // Only large widgets have room for the editorial spacer; on medium/small it
        // shoves the hero into the clip zone when Rich detail adds definition lines.
        let usesEditorialSpacer = size == .large || size == .extraLarge
        let mediumFitScale: CGFloat = {
            guard size == .medium, defLines > 0 else { return 1 }
            switch defLines {
            case 1: return 0.96
            case 2: return 0.91
            default: return 0.86
            }
        }()

        return VStack(alignment: centered ? .center : .leading, spacing: size == .small ? 6 : 8) {
            header(word, compact: size == .small, starSize: size == .small ? 14 : 16)
            if usesEditorialSpacer {
                Spacer(minLength: 0)
            }
            WidgetHeroText(word: word.word, typeface: typeface,
                           color: palette.primaryText, glow: palette.accent, size: heroSize)
                .frame(maxWidth: .infinity, alignment: elementAlignment)
            readingLine(word, size: size)
                .frame(maxWidth: .infinity, alignment: elementAlignment)
            Text(word.partOfSpeechLabel)
                .font(LFWTypography.font(.partOfSpeech, typeface: typeface, size: size == .small ? 11 : 13))
                .foregroundStyle(palette.accent)
                .frame(maxWidth: .infinity, alignment: elementAlignment)
                .multilineTextAlignment(centered ? .center : .leading)
            if defLines > 0 {
                Text(word.definition)
                    .font(LFWTypography.font(.definition, typeface: typeface, size: defSize))
                    .foregroundStyle(palette.primaryText.opacity(0.94))
                    .lineLimit(defLines)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(centered ? .center : .leading)
                    .frame(maxWidth: .infinity, alignment: elementAlignment)
            }
            if size == .extraLarge {
                Text("Tap to open · star to save")
                    .font(LFWTypography.font(.eyebrow, typeface: typeface, size: 10))
                    .kerning(1.2)
                    .foregroundStyle(palette.secondaryText)
                    .frame(maxWidth: .infinity, alignment: elementAlignment)
            }
        }
        .scaleEffect(mediumFitScale, anchor: .topLeading)
        .padding(padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: centered ? .top : .topLeading)
        .background(cardChrome)
    }

    /// Minimal layout: just the word + part of speech, centered and type-forward, on
    /// the bare background (no card, no eyebrow). The star stays reachable, tucked in
    /// the top-trailing corner.
    private func minimalBody(_ word: Word, size: WidgetLayoutSize) -> some View {
        VStack(spacing: 8) {
            WidgetHeroText(word: word.word, typeface: typeface,
                           color: palette.primaryText, glow: palette.accent,
                           size: heroSize(size, minimal: true))
                .frame(maxWidth: .infinity, alignment: .center)
            readingLine(word, size: size)
            Text(word.partOfSpeechLabel)
                .font(LFWTypography.font(.partOfSpeech, typeface: typeface, size: size == .small ? 11 : 14))
                .foregroundStyle(palette.accent)
                .multilineTextAlignment(.center)
        }
        .padding(size == .small ? 14 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .overlay(alignment: .topTrailing) {
            starButton(word, size: size == .small ? 14 : 16)
        }
    }

    /// The kana reading + rōmaji under the hero, when the word carries them (empty
    /// otherwise). Kept to a single line ("かいしゃ · kaisha") so learners who don't
    /// read kana still get a pronunciation without costing the layout extra height.
    /// Shared by the framed and minimal layouts.
    @ViewBuilder
    private func readingLine(_ word: Word, size: WidgetLayoutSize) -> some View {
        if let text = readingText(word) {
            Text(text)
                .font(LFWTypography.font(.uiBody, typeface: typeface, size: size == .small ? 11 : 13))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// Kana and rōmaji combined for the reading line: both when present, otherwise
    /// whichever exists. Nil for words with neither (e.g. English).
    private func readingText(_ word: Word) -> String? {
        switch (word.displayReading, word.romaji) {
        case let (kana?, romaji?): return "\(kana) · \(romaji)"
        case let (kana?, nil):     return kana
        case let (nil, romaji?):   return romaji
        case (nil, nil):           return nil
        }
    }

    private func heroSize(_ size: WidgetLayoutSize, minimal: Bool) -> CGFloat {
        switch size {
        case .small:      return minimal ? 40 : 32
        case .medium:     return minimal ? 46 : 36
        case .large:      return minimal ? 58 : 46
        case .extraLarge: return minimal ? 70 : 54
        }
    }

    private var cardChrome: some View {
        RoundedRectangle(cornerRadius: LFWRadius.surface, style: .continuous)
            .fill(entry.theme.palette.isLexuneEditorial ? Color.clear : palette.surface)
            .overlay(
                RoundedRectangle(cornerRadius: LFWRadius.surface, style: .continuous)
                    .strokeBorder(palette.primaryText.opacity(entry.theme.palette.isLexuneEditorial ? 0 : 0.10), lineWidth: 1)
            )
    }

    private func header(_ word: Word, compact: Bool, starSize: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.theme.palette.isLexuneEditorial ? "lexūne" : (compact ? "LEXŪNE" : "DISCOVER A WORD"))
                    .font(LFWTypography.font(.eyebrow, typeface: typeface, size: compact ? 9 : 10))
                    .kerning(compact ? 1.2 : 1.5)
                    .foregroundStyle(palette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if !entry.theme.palette.isLexuneEditorial {
                    Capsule().fill(palette.accent).frame(width: 20, height: 2.5)
                }
            }
            Spacer(minLength: 4)
            starButton(word, size: starSize)
        }
    }

    @ViewBuilder
    private func starButton(_ word: Word, size: CGFloat) -> some View {
        let symbol = entry.isStarred ? "star.fill" : "star"
        let color = entry.isStarred ? palette.accent : palette.secondaryText
        if interactiveStar, #available(iOS 17.0, *) {
            Button(intent: ToggleStarIntent(wordID: word.id)) {
                Image(systemName: symbol)
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: max(size + 12, 32), height: max(size + 12, 32))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.isStarred ? "Remove from practice list" : "Save to practice list")
        } else {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: max(size + 12, 32), height: max(size + 12, 32))
                .accessibilityHidden(true)
        }
    }

    // MARK: Lock screen

    private func accessoryInline(_ word: Word) -> some View {
        // Rōmaji earns the one line when present (readable without kana), else the
        // kana reading, else the part of speech.
        Text("\(word.word) · \(word.romaji ?? word.displayReading ?? word.partOfSpeechLabel)")
            .font(LFWTypography.font(.uiBody, typeface: typeface, size: 12))
            .widgetURL(deepLink(word))
    }

    private func accessoryRectangular(_ word: Word) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(readingText(word).map { "\(word.word)  \($0)" } ?? word.word)
                .font(LFWTypography.font(.uiTitle, typeface: typeface, size: 15))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(word.definition)
                .font(LFWTypography.font(.definition, typeface: typeface, size: 11))
                .lineLimit(2)
                .minimumScaleFactor(0.9)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(deepLink(word))
    }

    private func deepLink(_ word: Word) -> URL? {
        URL(string: "lexune://word/\(word.id)")
    }
}
