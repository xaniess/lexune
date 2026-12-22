import SwiftUI
import LFWDesignSystem

/// Original lexūne cover and spine materials projected as two connected
/// perpendicular faces. The shelf supplies a single rigid book pose.
struct ExploreBookFace: View {
    let volume: ExploreVolume
    let pose: BookMotion.Pose

    private let crimson = Color(red: 138/255.0, green: 0, blue: 1/255.0)
    private let paper = Color(red: 0.98, green: 0.96, blue: 0.93)
    private let height = CGFloat(BookMotion.bookHeight)

    private var binding: Color {
        switch volume.id {
        case "thought", "existence": return Color(red: 0.20, green: 0.19, blue: 0.18)
        case "nature", "growth": return Color(red: 0.32, green: 0.36, blue: 0.30)
        case "memory", "poetry": return Color(red: 0.40, green: 0.31, blue: 0.26)
        default: return crimson
        }
    }

    var body: some View {
        // Each face uses the same projective camera. Its layout frame is
        // independent of the projection and both share a precise hinge.
        Color.clear
            .frame(width: CGFloat(pose.width), height: CGFloat(BookMotion.shelfHeight))
            .overlay(alignment: .topLeading) {
                if pose.spine.visibleWidth > 0.15 {
                    spine
                        .overlay { RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.11 * pose.turn)) }
                        .frame(width: CGFloat(pose.spine.width), height: height)
                        .projectionEffect(projection(for: pose.spine))
                }
            }
            .overlay(alignment: .topLeading) {
                if pose.front.visibleWidth > 0.15 {
                    cover
                        .overlay { RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.12 * (1 - pose.turn))) }
                        .frame(width: CGFloat(pose.front.width), height: height)
                        .projectionEffect(projection(for: pose.front))
                }
            }
            .contentShape(Rectangle())
            .accessibilityHidden(true)
            .shadow(color: .black.opacity(0.11 + 0.09 * pose.pull),
                    radius: 1 + 3 * CGFloat(pose.pull), x: 1, y: 3 + 2 * CGFloat(pose.pull))
    }

    /// SwiftUI's ProjectionTransform maps local (u,v) with one homogeneous
    /// division. Compose the plane orientation and shared camera in that
    /// transform so the spine/front stay attached throughout the turn.
    private func projection(for face: BookMotion.Face) -> ProjectionTransform {
        let d = face.denominator
        let k = face.depthSlope
        var matrix = ProjectionTransform()
        matrix.m11 = CGFloat(face.dx + face.shiftX * k)
        matrix.m12 = CGFloat(face.shiftY * k)
        matrix.m13 = CGFloat(k)
        matrix.m21 = 0
        matrix.m22 = 1
        matrix.m23 = 0
        matrix.m31 = CGFloat(face.x + face.shiftX * d)
        matrix.m32 = CGFloat(-BookMotion.bookHeight / 2 + face.shiftY * d)
        matrix.m33 = CGFloat(d)
        return matrix
    }

    private var cover: some View {
        ZStack {
            // A back board and the exposed fore-edge sit behind the front cover.
            RoundedRectangle(cornerRadius: 3)
                .fill(binding)
                .padding(.leading, 5)
                .offset(x: 3, y: 2)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.89, green: 0.85, blue: 0.79))
                .padding(.leading, 7).padding(.vertical, 3)
                .offset(x: 2)
            RoundedRectangle(cornerRadius: 3)
                .fill(paper)
                .padding(.trailing, 4)
                .overlay {
                    LinearGradient(colors: [.black.opacity(0.13), .clear, .white.opacity(0.28), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .padding(.trailing, 4)
                }
                .overlay {
                    BookMaterialTexture(color: binding.opacity(0.10), isPaper: true)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .padding(.trailing, 4)
                }
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(binding.opacity(0.65), lineWidth: 0.8)
                .padding(.leading, 13).padding(6)
            VStack(spacing: 9) {
                Text("lexūne")
                    .font(.system(.caption2, design: .serif))
                    .tracking(2)
                Spacer(minLength: 4)
                Text(volume.title)
                    .font(LFWTypography.font(.uiTitle, typeface: .newsreader, size: 23, weight: 400))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.65)
                Capsule().fill(binding.opacity(0.65)).frame(width: 24, height: 1)
                Spacer(minLength: 4)
                Text(volume.subtitle)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundStyle(binding)
            .padding(.leading, 10).padding(14)
        }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1)
                .fill(LinearGradient(colors: [binding, .black.opacity(0.24), binding], startPoint: .leading, endPoint: .trailing))
                .frame(width: 10)
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { _ in
                    Rectangle().fill(binding.opacity(0.14)).frame(width: 1)
                }
            }.padding(.vertical, 3)
        }
    }

    private var spine: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(binding)
                .overlay {
                    LinearGradient(colors: [.black.opacity(0.27), .clear, .white.opacity(0.12), .black.opacity(0.19)],
                                   startPoint: .leading, endPoint: .trailing)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                .overlay {
                    BookMaterialTexture(color: .white.opacity(0.08), isPaper: false)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
                .padding(4)
            VStack {
                Rectangle().fill(Color.white.opacity(0.45)).frame(height: 1)
                Spacer()
                Rectangle().fill(Color.white.opacity(0.45)).frame(height: 1)
            }.padding(9)
        }
        .overlay {
            Text(volume.title)
                .font(LFWTypography.font(.uiBody, typeface: .newsreader, size: 13))
                .lineLimit(1)
                .frame(width: 181)
                .rotationEffect(.degrees(-90))
                .foregroundStyle(.white)
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.black.opacity(0.13)).frame(width: 3)
        }
    }
}


/// Fine, deterministic grain drawn from reusable surface paths. The
/// perspective animation transforms the material rather than regenerating it.
private struct BookMaterialTexture: View {
    let color: Color
    let isPaper: Bool

    private static let paperGrain = grain(width: CGFloat(BookMotion.coverWidth), spacing: 4, paper: true)
    private static let clothGrain = grain(width: CGFloat(BookMotion.spineWidth), spacing: 3, paper: false)

    private static func grain(width: CGFloat, spacing: CGFloat, paper: Bool) -> Path {
        var path = Path()
        for row in 0..<Int(CGFloat(BookMotion.bookHeight) / spacing) {
            for column in 0..<Int(width / spacing) {
                let seed = (row * 73 + column * 37 + row * column * 11) % 19
                let x = CGFloat(column) * spacing + CGFloat(seed % 3) * 0.6
                let y = CGFloat(row) * spacing + CGFloat(seed / 3) * 0.3
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + (paper ? 0.8 : 0.35),
                                         y: y + (paper ? 0.25 : 1.2)))
            }
        }
        return path
    }

    var body: some View {
        Canvas { context, _ in
            context.stroke(isPaper ? Self.paperGrain : Self.clothGrain,
                           with: .color(color), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
