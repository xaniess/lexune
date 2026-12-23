import SwiftUI
import UIKit

/// A horizontally browsable library. Swipe between volumes, tap a spine to
/// pull it out, then tap the exposed cover to read the selected volume.
struct ExploreBookShelf: View {
    let volumes: [ExploreVolume]
    @Binding var selectedID: String
    let onOpen: (ExploreVolume) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var legacyGestureActive = false
    @State private var panning = false
    @State private var drag: CGFloat = 0

    private var selectedIndex: Int {
        volumes.firstIndex { $0.id == selectedID } ?? 0
    }

    var body: some View {
        interactiveShelf
            .sensoryFeedback(.selection, trigger: selectedID)
    }

    private var shelf: some View {
        GeometryReader { geometry in
            let position = BookMotion.shelfPosition(index: selectedIndex,
                translation: reduceMotion ? 0 : Double(drag), count: volumes.count)
            ShelfStrip(volumes: volumes, selectedIndex: selectedIndex,
                       viewport: Double(geometry.size.width), reduceMotion: reduceMotion,
                       position: position, onTap: tap)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.44), value: selectedIndex)
        }
        .frame(height: CGFloat(BookMotion.shelfHeight))
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var interactiveShelf: some View {
        if #available(iOS 18.0, *) {
            // Recognize on the stationary viewport, not the moving books.
            // The native pan resolves direction before claiming the touch from
            // the enclosing vertical scroll view.
            shelf.gesture(ShelfHorizontalPan(
                onChange: { x in
                    panning = true
                    drag = max(-112, min(112, x))
                },
                onEnd: { x, velocity in
                    // UIKit reports points/second; give short flicks a small
                    // velocity projection, while long drags use actual travel.
                    let predicted = Double(x) + Double(velocity) * 0.12
                    select(BookMotion.target(index: selectedIndex, translation: Double(x),
                        predicted: predicted, count: volumes.count))
                    panning = false
                },
                onCancel: {
                    panning = false
                    resetDrag()
                }
            ))
        } else {
            // Keep iOS 17 support. The older SwiftUI gesture path uses a
            // stationary global coordinate space as well.
            shelf.simultaneousGesture(DragGesture(minimumDistance: 14, coordinateSpace: .global)
                .updating($legacyGestureActive) { _, active, _ in active = true }
                .onChanged { value in
                    guard BookMotion.isHorizontalPan(x: Double(value.translation.width),
                                                     y: Double(value.translation.height)) else {
                        drag = 0
                        return
                    }
                    drag = max(-112, min(112, value.translation.width))
                }
                .onEnded { value in
                    let x = Double(value.translation.width), y = Double(value.translation.height)
                    guard BookMotion.isHorizontalPan(x: x, y: y) else { resetDrag(); return }
                    select(BookMotion.target(index: selectedIndex, translation: x,
                        predicted: Double(value.predictedEndTranslation.width), count: volumes.count))
                })
                .onChange(of: legacyGestureActive) { _, active in
                    if !active && drag != 0 { resetDrag() }
                }
        }
    }

    private func tap(_ index: Int) {
        guard volumes.indices.contains(index), !panning, abs(drag) < 1 else { return }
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

/// UIKit arbitrates the direction *before* either the shelf or the containing
/// ScrollView begins moving. A SwiftUI simultaneous DragGesture can be
/// cancelled by the scroll view before its onEnded callback is delivered.
@available(iOS 18.0, *)
private struct ShelfHorizontalPan: UIGestureRecognizerRepresentable {
    let onChange: (CGFloat) -> Void
    let onEnd: (CGFloat, CGFloat) -> Void
    let onCancel: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = true
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        // Window-space travel stays stable while the shelf changes geometry.
        let x = pan.translation(in: nil).x
        switch pan.state {
        case .began, .changed:
            onChange(x)
        case .ended:
            onEnd(x, pan.velocity(in: nil).x)
        case .cancelled, .failed:
            onCancel()
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let translation = pan.translation(in: nil)
            // Some first recognition callbacks report zero translation;
            // velocity still gives the intended initial direction.
            let direction = hypot(translation.x, translation.y) > 1
                ? translation : pan.velocity(in: nil)
            return BookMotion.isHorizontalPan(x: Double(direction.x), y: Double(direction.y))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            // Resolve this shelf's direction before a competing scroll pan.
            // Vertical and diagonal gestures fail immediately, releasing the
            // scroll view. Do not change any navigation or button recognizers.
            guard let scroll = otherGestureRecognizer.view as? UIScrollView else { return false }
            return otherGestureRecognizer === scroll.panGestureRecognizer
        }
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
