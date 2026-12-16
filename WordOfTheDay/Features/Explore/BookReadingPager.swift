import SwiftUI

/// Interactive rigid-page turn. This is a perspective hinge, not a deforming
/// paper mesh. Keep the actual page content in SwiftUI's navigation environment.
struct BookReadingPager<Page: View>: View {
    let count: Int
    @Binding var selection: Int
    @ViewBuilder let page: (Int) -> Page
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0

    private var direction: Int { drag < 0 ? 1 : -1 }
    private var neighbor: Int { selection + direction }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let valid = (0..<count).contains(neighbor)
            let progress = valid ? min(abs(drag) / width, 1) : 0
            ZStack {
                if valid && abs(drag) > 1 && !reduceMotion {
                    page(neighbor)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if (0..<count).contains(selection) {
                    page(selection)
                        .id(selection)
                        .rotation3DEffect(
                            .degrees(reduceMotion ? 0 : -Double(direction) * 76 * Double(progress)),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: direction > 0 ? .leading : .trailing,
                            perspective: 0.6)
                        .overlay {
                            if !reduceMotion && progress > 0 {
                                LinearGradient(colors: [.clear, .black.opacity(Double(progress) * 0.20)],
                                    startPoint: direction > 0 ? .leading : .trailing,
                                    endPoint: direction > 0 ? .trailing : .leading)
                                    .allowsHitTesting(false)
                            }
                        }
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.4 else { return }
                    drag = min(width, max(-width, value.translation.width))
                }
                .onEnded { value in
                    let x = value.translation.width
                    let y = value.translation.height
                    let horizontal = abs(x) > abs(y) * 1.4
                    let target = horizontal ? BookMotion.target(index: selection,
                        translation: Double(x), predicted: Double(value.predictedEndTranslation.width),
                        count: count) : selection
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                        selection = target
                        drag = 0
                    }
                })
        }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(1)
            case .decrement: move(-1)
            @unknown default: break
            }
        }
    }

    private func move(_ offset: Int) {
        guard count > 0 else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            selection = Int(BookMotion.clamp(Double(selection + offset), count: count))
        }
    }
}
