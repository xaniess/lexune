import SwiftUI
import LFWDesignSystem

/// The widget's backdrop, chosen by `WidgetBackgroundStyle`. Lives in `Shared/` so
/// both the widget (as its `containerBackground`) and the in-app Settings preview
/// render the exact same backdrop. Only SwiftUI + the design system — no WidgetKit.
public struct WidgetBackground: View {
    public let theme: LFWThemeConfig
    public let style: WidgetBackgroundStyle

    public init(theme: LFWThemeConfig, style: WidgetBackgroundStyle) {
        self.theme = theme
        self.style = style
    }

    private var palette: LFWPaletteColors { theme.colors }

    public var body: some View {
        if theme.palette.isLexuneEditorial, style != .accent {
            palette.backgroundTop
        } else {
            switch style {
        case .blobs:
            ZStack {
                LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [palette.accent.opacity(0.20), .clear],
                               center: .topLeading, startRadius: 0, endRadius: 220)
                RadialGradient(colors: [palette.accent.opacity(0.10), .clear],
                               center: .bottomTrailing, startRadius: 0, endRadius: 180)
            }
        case .gradient:
            LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .accent:
            ZStack {
                LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [palette.accent.opacity(theme.palette.isLexuneEditorial ? 0.10 : 0.55), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 280)
            }
        }
        }
    }
}
