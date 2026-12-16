import SwiftUI
import LFWDesignSystem

/// Two perpendicular faces with an expanding layout slot. A lightweight
/// native prototype, not a physically rendered 3D book.
struct ExploreBookFace: View {
    let volume: ExploreVolume
    let progress: Double
    let reduceMotion: Bool

    private let crimson = Color(red: 138/255.0, green: 0, blue: 1/255.0)
    private let paper = Color(red: 0.98, green: 0.96, blue: 0.93)
    private let height: CGFloat = 224
    private let coverWidth: CGFloat = 154
    private let spineWidth: CGFloat = 46
    private var opening: Double { reduceMotion ? (progress >= 0.5 ? 1 : 0) : progress }

    private var binding: Color {
        switch volume.id {
        case "thought", "existence": return Color(red: 0.20, green: 0.19, blue: 0.18)
        case "nature", "growth": return Color(red: 0.32, green: 0.36, blue: 0.30)
        case "memory", "poetry": return Color(red: 0.40, green: 0.31, blue: 0.26)
        default: return crimson
        }
    }

    var body: some View {
        ZStack {
            cover
                .frame(width: coverWidth, height: height)
                .rotation3DEffect(.degrees(-90 * (1 - opening)),
                                  axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(opening)
            spine
                .frame(width: spineWidth, height: height)
                .rotation3DEffect(.degrees(90 * opening),
                                  axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(1 - opening)
        }
        .frame(width: CGFloat(BookMotion.width(opening: progress)), height: height)
        .clipped()
        .contentShape(Rectangle())
        .accessibilityHidden(true)
        .shadow(color: .black.opacity(0.10 + 0.07 * opening), radius: 1 + 3 * CGFloat(opening), x: 1, y: 3)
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
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
                .padding(4)
            VStack {
                Rectangle().fill(Color.white.opacity(0.45)).frame(height: 1)
                Spacer()
                Rectangle().fill(Color.white.opacity(0.45)).frame(height: 1)
            }.padding(9)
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
