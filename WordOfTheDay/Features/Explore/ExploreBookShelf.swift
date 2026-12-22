import SwiftUI

/// A horizontally browsable library. Swipe between volumes, tap a spine to
/// pull it out, then tap the exposed cover to read the selected volume.
struct ExploreBookShelf: View {
    let volumes: [ExploreVolume]
    @Binding var selectedID: String
    let onOpen: (ExploreVolume) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var gestureActive = false
    @State private var drag: CGFloat = 0

    private var selectedIndex: Int {
        volumes.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        GeometryReader { geometry in
            let position = BookMotion.shelfPosition(index: selectedIndex,
                translation: reduceMotion ? 0 : Double(drag), count: volumes.count)
            ShelfStrip(volumes: volumes, selectedIndex: selectedIndex,
                       viewport: Double(geometry.size.width), reduceMotion: reduceMotion,
                       position: position, onTap: tap)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.44), value: selectedIndex)
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance: 14)
                    .updating($gestureActive) { _, active, _ in active = true }
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) * 1.3 else {
                            drag = 0
                            return
                        }
                        drag = max(-112, min(112, value.translation.width))
                    }
                    .onEnded { value in
                        let x = value.translation.width, y = value.translation.height
                        guard abs(x) > abs(y) * 1.3 else { resetDrag(); return }
                        select(BookMotion.target(index: selectedIndex, translation: Double(x),
                            predicted: Double(value.predictedEndTranslation.width), count: volumes.count))
                    })
                .onChange(of: gestureActive) { _, active in
                    // Also clean up a gesture that the parent ScrollView cancels.
                    if !active && drag != 0 { resetDrag() }
                }
        }
        .frame(height: CGFloat(BookMotion.shelfHeight))
        .sensoryFeedback(.selection, trigger: selectedID)
    }

    private func tap(_ index: Int) {
        guard volumes.indices.contains(index), abs(drag) < 1 else { return }
        if volumes[index].id == selectedID {
            onOpen(volumes[index])
        } else {
            select(index)
        }
    }

    private func resetDrag() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) { drag = 0 }
    }

    private func select(_ index: Int) {
        guard volumes.indices.contains(index) else { resetDrag(); return }
        // Animate only the shelf. Animating the parent's title/navigation
        // tree can leave the accessibility hierarchy in a transitional state.
        selectedID = volumes[index].id
        resetDrag()
    }
}

/// Animate the single continuous shelf position, recomputing every pose and
/// its projected layout at the actual intermediate value. This keeps the
/// perspective hinge, pull-out phase, and neighboring slots in sync.
private struct ShelfStrip: View, Animatable {
    let volumes: [ExploreVolume]
    let selectedIndex: Int
    let viewport: Double
    let reduceMotion: Bool
    var position: Double
    let onTap: (Int) -> Void

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        let layout = BookMotion.shelfLayout(count: volumes.count, position: position,
                                           viewport: viewport, reduceMotion: reduceMotion)
        HStack(spacing: CGFloat(BookMotion.gap)) {
            ForEach(Array(volumes.enumerated()), id: \.element.id) { index, volume in
                let pose = layout.poses[index]
                let x = layout.origins[index] + layout.offset
                let visible = x + pose.width > 0 && x < viewport
                let nearby = x + pose.width > -BookMotion.spineWidth * 2
                    && x < viewport + BookMotion.spineWidth * 2

                // Keep a stable, ordinary rectangular button in the horizontal
                // layout. The projected artwork is decorative and cannot steal
                // a neighboring spine's taps or expand its accessibility frame.
                Button { onTap(index) } label: {
                    Color.clear
                        .frame(width: CGFloat(pose.width), height: CGFloat(BookMotion.shelfHeight))
                        .overlay {
                            if nearby {
                                ExploreBookFace(volume: volume, pose: pose)
                                    .allowsHitTesting(false)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(volume.title + ", " + volume.subtitle)
                .accessibilityHint(index == selectedIndex
                    ? "Opens the volume for reading" : "Pulls the volume out of the shelf")
                .accessibilityIdentifier("volume-" + volume.id)
                .accessibilityAddTraits(index == selectedIndex ? [.isButton, .isSelected] : .isButton)
                .accessibilityHidden(!visible)
                .allowsHitTesting(visible)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .offset(x: CGFloat(layout.offset))
        .frame(width: CGFloat(viewport), height: CGFloat(BookMotion.shelfHeight), alignment: .leading)
        .clipped()
        // The animatable position above already supplies intermediate values.
        // Do not start independent animations for projected faces/slot widths.
        .transaction { $0.animation = nil; $0.disablesAnimations = true }
    }
}
