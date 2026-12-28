import SwiftUI
import LFWDesignSystem

/// The day's word rendered at rest weight in the user's variable typeface, with a
/// soft accent glow behind it. Shared by the Home Screen widget
/// (`WordWidgetView`) and the Settings live preview (`WidgetPreviewCard`) so the
/// two render the hero identically and can't visually drift.
///
/// A single scalable text layout avoids multiple expensive font and blur trees.
/// Long words shrink to fit the widget width without truncating.
///
/// Distinct from `HeroWordView`, the app's *animated* hero (its weight axis
/// settles in on appear). This one is static — for contexts that don't animate,
/// like the widget and its preview.
struct WidgetHeroText: View {
    let word: String
    let typeface: LFWTypeface
    /// The word's fill (typically `palette.primaryText`).
    let color: Color
    /// The glow tint (typically `palette.accent`); its opacity is applied here.
    let glow: Color
    let size: CGFloat
    /// Last-resort floor, multiplied by 0.65 of the nominal size.
    var minimumScaleFactor: CGFloat = 0.55

    var body: some View {
        // One text tree, not four font/layout candidates and blurred surfaces.
        // Widget extensions have a much tighter render budget than the app.
        hero(at: size)
            .minimumScaleFactor(minimumScaleFactor * 0.65)
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
    }

    private func hero(at size: CGFloat) -> some View {
        Group {
            if word.containsCJK {
                // Latin-only variable fonts can't set CJK; match the hero weight
                // with the system face (which cascades to Hiragino).
                Text(word)
                    .font(.system(size: size, weight: .semibold))
            } else if LFWVariableFont.isRegistered(typeface.family) {
                Text(word)
                    .font(.lfwVariable(typeface.family, size: size, axes: axes(at: size)))
            } else {
                Text(word)
                    .font(LFWTypography.font(.heroWord, typeface: typeface, size: size))
            }
        }
        .foregroundStyle(color)
        .background(
            RadialGradient(colors: [glow.opacity(0.12), .clear],
                           center: .center, startRadius: 0, endRadius: size * 0.85)
                .accessibilityHidden(true)
        )
    }

    /// Variable-font axes: rest weight, plus optical size when the face supports it.
    private func axes(at size: CGFloat) -> [Int: CGFloat] {
        var axes: [Int: CGFloat] = [LFWVariableFont.weight: 560]
        if typeface.hasOpticalSize {
            axes[LFWVariableFont.opticalSize] = min(max(size, 9), 144)
        }
        return axes
    }
}
