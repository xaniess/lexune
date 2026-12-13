import SwiftUI
import LFWDesignSystem

/// Two perpendicular faces with an expanding layout slot. A lightweight
/// native prototype, not a physically rendered 3D book.
struct ExploreBookFace: View {
    let volume: ExploreVolume
    let active: Bool
    let reduceMotion: Bool

    private let crimson = Color(red: 138/255.0, green: 0, blue: 1/255.0)
    private let paper = Color(red: 0.98, green: 0.96, blue: 0.93)
    private let height: CGFloat = 205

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
                .frame(width: 145, height: height)
                .rotation3DEffect(.degrees(active || reduceMotion ? 0 : -90),
                                  axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(active ? 1 : 0)
            spine
                .frame(width: 44, height: height)
                .rotation3DEffect(.degrees(active && !reduceMotion ? 90 : 0),
                                  axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                .opacity(active ? 0 : 1)
        }
        .frame(width: active ? 145 : 44, height: height)
        .clipped()
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }

    private var cover: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3).fill(paper)
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(binding.opacity(0.65), lineWidth: 0.8)
                .padding(.leading, 13).padding(6)
            VStack(spacing: 9) {
                Text("lexūne")
                    .font(.system(.caption2, design: .serif))
                    .tracking(2)
                Spacer(minLength: 4)
                Text(volume.title)
                    .font(LFWTypography.font(.uiTitle, typeface: .newsreader, size: 22))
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
            RoundedRectangle(cornerRadius: 1).fill(binding).frame(width: 9)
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
            RoundedRectangle(cornerRadius: 3).fill(binding)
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
                .frame(width: 168)
                .rotationEffect(.degrees(-90))
                .foregroundStyle(.white)
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.black.opacity(0.13)).frame(width: 3)
        }
    }
}
