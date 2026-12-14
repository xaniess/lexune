import SwiftUI

/// Compact cloth-bound visual identity, stable for each collection UUID.
struct CollectionCover: View {
    let id: UUID

    private var binding: Color {
        let colors: [Color] = [
            Color(red: 138/255.0, green: 0, blue: 1/255.0),
            Color(red: 0.25, green: 0.23, blue: 0.22),
            Color(red: 0.48, green: 0.31, blue: 0.28),
            Color(red: 0.32, green: 0.36, blue: 0.30)
        ]
        return colors[Int(id.uuidString.utf8.reduce(0) { ($0 + Int($1)) % colors.count })]
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3).fill(binding).offset(x: 2, y: 1)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.93, green: 0.89, blue: 0.83))
                .padding(.vertical, 2).padding(.leading, 4).offset(x: 1)
            RoundedRectangle(cornerRadius: 3)
                .fill(binding)
                .padding(.trailing, 3)
                .overlay(alignment: .leading) {
                    Rectangle().fill(Color.black.opacity(0.18)).frame(width: 5)
                }
            RoundedRectangle(cornerRadius: 1)
                .strokeBorder(Color.white.opacity(0.48), lineWidth: 0.5)
                .padding(.leading, 9).padding(.trailing, 8).padding(.vertical, 7)
            VStack(spacing: 3) {
                Rectangle().frame(width: 14, height: 1)
                Rectangle().frame(width: 10, height: 1)
            }
            .foregroundStyle(.white.opacity(0.75))
        }
        .frame(width: 40, height: 54)
        .shadow(color: .black.opacity(0.12), radius: 2, x: 1, y: 2)
        .accessibilityHidden(true)
    }
}
