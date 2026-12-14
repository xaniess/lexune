import SwiftUI
import UIKit

/// Native interaction material on iOS 26; deliberately ordinary controls on older OSes.
struct LexuneGlassButton: ViewModifier {
    var prominent = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *), !reduceTransparency {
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
