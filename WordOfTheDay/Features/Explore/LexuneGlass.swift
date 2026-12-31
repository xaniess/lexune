import SwiftUI
import UIKit
import LFWDesignSystem

/// Native interaction material on iOS 26; deliberately ordinary controls on older OSes.
struct LexuneGlassButton: ViewModifier {
    var prominent = false
    var palette: LFWPaletteColors? = nil
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder func body(content: Content) -> some View {
        if prominent, let palette {
            // The system glass prominent style can render white text on a pale
            // surface when the active tint is white. Own both paired colors.
            content.buttonStyle(ContrastPillStyle(palette: palette))
        } else if #available(iOS 26.0, *), !reduceTransparency {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else if prominent {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}


/// One optical surface for related actions, with separate accessible hit targets.
struct LexuneActionCluster: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), !reduceTransparency {
            content.padding(.horizontal, 5).padding(.vertical, 2)
                .glassEffect(.regular, in: .capsule)
        } else {
            content.padding(.horizontal, 5).padding(.vertical, 2)
                .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
        }
    }
}

private struct ContrastPillStyle: ButtonStyle {
    let palette: LFWPaletteColors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(palette.backgroundTop)
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            .background(palette.primaryText, in: Capsule())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.87 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}
