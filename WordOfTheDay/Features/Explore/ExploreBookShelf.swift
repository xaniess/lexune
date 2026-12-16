import SwiftUI

/// The selection follows the finger. Neighboring volumes make room for the
/// emerging cover; no scroll-position feedback loop or nested horizontal scroll.
struct ExploreBookShelf: View {
    let volumes: [ExploreVolume]
    @Binding var selectedID: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0

    private var selectedIndex: Int {
        volumes.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        GeometryReader { geometry in
            let position = BookMotion.shelfPosition(index: selectedIndex,
                translation: reduceMotion ? 0 : Double(drag), count: volumes.count)
            let widths = volumes.indices.map { BookMotion.width(opening: BookMotion.opening(at: $0, position: position)) }
            let lower = Int(position.rounded(.down))
            let upper = min(lower + 1, max(0, volumes.count - 1))
            let center = widths.isEmpty ? 0 : centerOf(lower, widths: widths) +
                (centerOf(upper, widths: widths) - centerOf(lower, widths: widths)) * (position - Double(lower))
            let total = widths.reduce(0, +) + Double(max(0, widths.count - 1)) * 5
            let viewport = Double(geometry.size.width)
            let anchor = min(max(center, viewport / 2), max(viewport / 2, total - viewport / 2))
            HStack(spacing: 5) {
                ForEach(Array(volumes.enumerated()), id: \.element.id) { index, volume in
                    let opening = BookMotion.opening(at: index, position: position)
                    Button {
                        select(index)
                    } label: {
                        ExploreBookFace(volume: volume, progress: opening, reduceMotion: reduceMotion)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(volume.title + ", " + volume.subtitle)
                    .accessibilityIdentifier("volume-" + volume.id)
                    .accessibilityAddTraits(index == selectedIndex ? .isSelected : [])
                    .accessibilityHidden(abs(centerOf(index, widths: widths) - anchor) > viewport / 2 + widths[index] / 2)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .offset(x: geometry.size.width / 2 - CGFloat(anchor))
            .frame(width: geometry.size.width, height: 236, alignment: .leading)
            .clipped()
            .contentShape(Rectangle())
            .accessibilityIdentifier("volume-shelf")
            .gesture(DragGesture(minimumDistance: 12)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    drag = max(-112, min(112, value.translation.width))
                }
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else {
                        resetDrag()
                        return
                    }
                    select(BookMotion.target(index: selectedIndex, translation: Double(value.translation.width),
                        predicted: Double(value.predictedEndTranslation.width), count: volumes.count))
                })
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: select(selectedIndex + 1)
                case .decrement: select(selectedIndex - 1)
                @unknown default: break
                }
            }
        }
        .frame(height: 236)
    }

    private func centerOf(_ index: Int, widths: [Double]) -> Double {
        guard widths.indices.contains(index) else { return 0 }
        return widths.prefix(index).reduce(0, +) + Double(index) * 5 + widths[index] / 2
    }

    private func resetDrag() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) { drag = 0 }
    }

    private func select(_ index: Int) {
        guard volumes.indices.contains(index) else { resetDrag(); return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.32)) {
            selectedID = volumes[index].id
            drag = 0
        }
    }
}
