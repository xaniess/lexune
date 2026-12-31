import SwiftUI
import LFWDesignSystem

/// Typeface + color theming, difficulty, and an honest About section. Writes
/// every change through `AppModel` so the widget updates too.
struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var refreshFeedback = 0

    private var typeface: LFWTypeface { model.theme.typeface }
    private var palette: LFWPaletteColors { model.theme.colors }

    var body: some View {
        ThemedScreen(theme: model.theme) {
            NavigationStack {
                Form {
                    widgetSection
                    widgetRotationSection
                    NotificationSettings()
                    widgetBackgroundSection
                    widgetLayoutSection
                    editorialPresetSection
                    typefaceSection
                    colorSection
                    languagesSection
                    difficultySection
                    aboutSection
                }
                .environment(\.defaultMinListRowHeight, 1)
                .modifier(ThemedFormChrome(palette: palette))
                .foregroundStyle(palette.primaryText)
                .navigationTitle("Settings")
            }
        }
    }

    // MARK: Widget

    private var widgetSection: some View {
        Section {
            // The preview deliberately shows the primary (first-enabled)
            // language — the same word an unconfigured "App Default" widget
            // shows. Per-widget languages are previewed on the widget itself.
            if let word = model.service.widgetWord(store: model.store, language: model.store.primaryLanguage) {
                WidgetPreviewCard(word: word,
                                  theme: model.theme,
                                  widgetPreferences: model.widgetPreferences)
                    .frame(height: WidgetPreviewCard.previewHeight)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            ForEach(WidgetDetailLevel.allCases) { level in
                styleRow(title: level.displayName,
                         subtitle: level.subtitle,
                         selected: model.widgetPreferences.detailLevel == level) {
                    var prefs = model.widgetPreferences
                    prefs.detailLevel = level
                    model.setWidgetPreferences(prefs)
                }
            }
        } header: {
            Text("Home Screen widget")
        } footer: {
            Text("These set the default look for your widgets. Each widget on the Home Screen can also be customized on its own — long-press it and tap Edit Widget.")
                .foregroundStyle(palette.secondaryText)
        }
    }

    private var widgetRotationSection: some View {
        Section {
            HStack {
                Text("New word").foregroundStyle(palette.primaryText)
                Spacer(minLength: 8)
                Menu {
                    ForEach([24, 12, 6, 3, 1], id: \.self) { hours in
                        Button {
                            model.setWidgetRotationHours(hours)
                        } label: {
                            if hours == model.widgetRotationHours {
                                Label(rotationTitle(hours), systemImage: "checkmark")
                            } else {
                                Text(rotationTitle(hours))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(rotationTitle(model.widgetRotationHours))
                        Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(palette.primaryText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(palette.primaryText.opacity(0.09), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New word rotation")
                .accessibilityValue(rotationTitle(model.widgetRotationHours))
                .accessibilityIdentifier("widget-rotation-menu")
            }
            Button {
                model.reloadWidget()
                refreshFeedback += 1
            } label: {
                Label("Refresh widgets", systemImage: "arrow.clockwise")
                    .foregroundStyle(palette.primaryText)
            }
            .sensoryFeedback(.selection, trigger: refreshFeedback)
            if !AppGroup.isAvailable {
                Label("Shared widget storage unavailable. Widgets can still show words, but preferences and bookmarks will not sync until app and widget are signed with the same App Group.", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(palette.secondaryText)
                    .accessibilityIdentifier("widget-sharing-warning")
            }
        } header: {
            Text("Widget rotation")
        } footer: {
            Text("lexūne prepares words ahead of time. iOS decides when widgets actually refresh.")
                .foregroundStyle(palette.secondaryText)
        }
    }

    private func rotationTitle(_ hours: Int) -> String {
        switch hours {
        case 24: return "Once a day"
        case 1: return "Every hour"
        default: return "Every \(hours) hours"
        }
    }

    private var widgetBackgroundSection: some View {
        Section("Widget background") {
            ForEach(WidgetBackgroundStyle.allCases) { style in
                styleRow(title: style.displayName,
                         subtitle: style.subtitle,
                         selected: model.widgetPreferences.backgroundStyle == style) {
                    var prefs = model.widgetPreferences
                    prefs.backgroundStyle = style
                    model.setWidgetPreferences(prefs)
                }
            }
        }
    }

    private var widgetLayoutSection: some View {
        Section("Widget layout") {
            ForEach(WidgetLayoutStyle.allCases) { style in
                styleRow(title: style.displayName,
                         subtitle: style.subtitle,
                         selected: model.widgetPreferences.layoutStyle == style) {
                    var prefs = model.widgetPreferences
                    prefs.layoutStyle = style
                    model.setWidgetPreferences(prefs)
                }
            }
        }
    }

    /// A selectable preference row (title + optional subtitle + checkmark) shared
    /// by the detail / background / layout pickers and the language toggles.
    @ViewBuilder
    private func styleRow(title: String, subtitle: String?, selected: Bool,
                          _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(palette.primaryText)
                    if let subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(palette.secondaryText)
                    }
                }
                Spacer()
                Image(systemName: "checkmark")
                    .foregroundStyle(palette.accent)
                    .opacity(selected ? 1 : 0)
                    .scaleEffect(selected || reduceMotion ? 1 : 0.75)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: selected)
                    .accessibilityHidden(true)
            }
        }
        .tint(palette.accent)
    }

    private var editorialPresetSection: some View {
        Section("Appearance") {
            Button {
                model.setTheme(.lexuneDefault)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Lexūne Paper").font(LFWTypography.font(.uiTitle, typeface: .newsreader, size: 22))
                        Text("White, crimson and editorial typography").font(.caption)
                            .foregroundStyle(palette.secondaryText)
                    }
                    Spacer()
                    if model.theme == .lexuneDefault {
                        Image(systemName: "checkmark").foregroundStyle(palette.accent)
                    }
                }
                .foregroundStyle(palette.primaryText)
            }
        }
    }

    // MARK: Typeface

    private var typefaceSection: some View {
        Section("Typeface") {
            ForEach(LFWTypeface.allCases) { face in
                Button {
                    var theme = model.theme
                    theme.typeface = face
                    model.setTheme(theme)
                } label: {
                    HStack {
                        Text("Eloquent")
                            .font(LFWTypography.font(.uiTitle, typeface: face, size: 22))
                            .foregroundStyle(palette.primaryText)
                        Spacer()
                        Text(face.displayName)
                            .foregroundStyle(palette.secondaryText)
                        if face == typeface {
                            Image(systemName: "checkmark").foregroundStyle(palette.accent)
                        }
                    }
                }
                .tint(palette.accent)
            }
        }
    }

    // MARK: Color

    private var colorSection: some View {
        Section("Color") {
            ForEach(LFWPalette.allCases) { paletteOption in
                Button {
                    var theme = model.theme
                    theme.palette = paletteOption
                    model.setTheme(theme)
                } label: {
                    HStack(spacing: 12) {
                        swatch(paletteOption)
                        Text(paletteOption.displayName).foregroundStyle(palette.primaryText)
                        Spacer()
                        if paletteOption == model.theme.palette {
                            Image(systemName: "checkmark").foregroundStyle(palette.accent)
                        }
                    }
                }
                .tint(palette.accent)
            }

            VStack(alignment: .leading) {
                Text("Accent hue")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
                Slider(
                    value: Binding(
                        get: { model.theme.accentHueShift },
                        set: { newValue in
                            var theme = model.theme
                            theme.accentHueShift = newValue
                            model.setTheme(theme, reloadWidget: false)
                        }
                    ),
                    in: -180...180, step: 5,
                    onEditingChanged: { editing in
                        if !editing { model.reloadWidget() }
                    }
                )
                .tint(palette.accent)
            }
        }
    }

    private func swatch(_ paletteOption: LFWPalette) -> some View {
        let c = paletteOption.colors
        return RoundedRectangle(cornerRadius: LFWRadius.chip, style: .continuous)
            .fill(LinearGradient(colors: [c.backgroundTop, c.backgroundBottom],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 44, height: 28)
            .overlay(Circle().fill(c.accent).frame(width: 10, height: 10).padding(5),
                     alignment: .bottomTrailing)
            .overlay(RoundedRectangle(cornerRadius: LFWRadius.chip)
                .strokeBorder(.black.opacity(0.1)))
    }

    // MARK: Languages

    private var languagesSection: some View {
        Section {
            ForEach(Language.allCases) { language in
                let isOn = model.enabledLanguages.contains(language)
                styleRow(title: language.displayName,
                         subtitle: language.nativeName != language.displayName ? language.nativeName : nil,
                         selected: isOn) {
                    toggleLanguage(language)
                }
                // The last language can't be turned off — there'd be no daily word.
                .disabled(isOn && model.enabledLanguages.count == 1)
            }
        } header: {
            Text("Languages")
        } footer: {
            Text("Each language gets its own daily word and its own level. Add a widget per language from the Home Screen (long-press → Edit Widget).")
                .foregroundStyle(palette.secondaryText)
        }
    }

    private func toggleLanguage(_ language: Language) {
        var languages = model.enabledLanguages
        if let idx = languages.firstIndex(of: language) {
            guard languages.count > 1 else { return }
            languages.remove(at: idx)
        } else {
            languages.append(language)   // the store normalizes order + dedupes
        }
        model.setLanguages(languages)
    }

    // MARK: Difficulty

    private var difficultySection: some View {
        Section {
            ForEach(model.enabledLanguages) { language in
                Stepper(value: Binding(get: { model.band(for: language) },
                                       set: { model.setBand($0, for: language) }),
                        in: 1...language.maxBand) {
                    HStack {
                        Text(model.enabledLanguages.count > 1 ? language.displayName : "Difficulty")
                        Spacer()
                        Text(language.levelName(forBand: model.band(for: language)))
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .tint(palette.accent)
            }
        } header: {
            if model.enabledLanguages.count > 1 { Text("Difficulty") }
        } footer: {
            Text("Each level draws only from its own words, so moving up trades the easier ones away rather than adding to them. Marking words as known or still-learning nudges this automatically.")
                .foregroundStyle(palette.secondaryText)
        }
    }

    // MARK: About

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                Spacer()
                Text(appVersion).foregroundStyle(palette.secondaryText)
            }
            Label("Free. No account, no tracking, no analytics.", systemImage: "lock.fill")
                .font(.footnote)
                .foregroundStyle(palette.secondaryText)
            Text("lexūne · a personal lūtera project")
                .font(.footnote)
                .foregroundStyle(palette.secondaryText)
            Link(destination: AppLinks.repository) {
                Label("Upstream source & attribution", systemImage: "book.closed")
            }
            NavigationLink {
                LegalNoticesView()
            } label: {
                Label("Licenses & acknowledgements", systemImage: "doc.text")
            }
            .accessibilityIdentifier("legal-notices")
            DisclosureGroup("Acknowledgements") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("The initial English word list and its definitions were written for A New Word Every Day and are dedicated to the public domain (CC0) — free for anyone to use.")
                    Text("The Japanese word list, kana readings, and JLPT-level difficulty bands derive from Jonathan Waller's JLPT resources (tanos.co.uk, CC BY), via the community-maintained jamsinclair/open-anki-jlpt-decks (MIT). The English definitions shown for Japanese words were written for the upstream app.")
                    Text("Typefaces — Fraunces, Literata, Newsreader, Source Serif 4, Inter, Source Sans 3, Recursive — are licensed under the SIL Open Font License 1.1.")
                    Text("Review scheduling uses FSRS-6, implemented on-device (algorithm ported from open-spaced-repetition/py-fsrs, MIT License).")
                    Text("The generated dictionary and its search index have separate CC BY-SA 4.0 terms for Lexūne’s adaptations. WordNet, frequency data and the optional MiniLM encoder keep their upstream licenses and credits.")
                    Text("App source code is MIT licensed.")
                }
                .font(.footnote)
                .foregroundStyle(palette.secondaryText)
            }
            .tint(palette.accent)
        }
    }
}

/// Full, readable notices are bundled rather than requiring an internet connection.
private struct LegalNoticesView: View {
    private var files: [URL] {
        guard let directory = Bundle.main.url(forResource: "LegalResources", withExtension: nil),
              let urls = try? FileManager.default.contentsOfDirectory(at: directory,
                  includingPropertiesForKeys: nil) else { return [] }
        return urls.filter { $0.pathExtension.lowercased() == "txt" }.sorted { a, b in
            if a.lastPathComponent == "ATTRIBUTIONS.txt" { return b.lastPathComponent != "ATTRIBUTIONS.txt" }
            if b.lastPathComponent == "ATTRIBUTIONS.txt" { return false }
            return a.lastPathComponent.localizedStandardCompare(b.lastPathComponent) == .orderedAscending
        }
    }

    private func title(_ url: URL) -> String {
        if url.lastPathComponent == "ATTRIBUTIONS.txt" { return "Attributions" }
        return url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "-", with: " ")
    }

    var body: some View {
        List(files, id: \.self) { url in
            NavigationLink {
                ScrollView {
                    Text((try? String(contentsOf: url, encoding: .utf8)) ?? "License text unavailable")
                        .font(.footnote)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle(title(url))
                .navigationBarTitleDisplayMode(.inline)
            } label: {
                Text(title(url))
            }
        }
        .overlay {
            if files.isEmpty {
                ContentUnavailableView("License texts unavailable", systemImage: "doc.text")
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
