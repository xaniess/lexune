import Foundation

struct ExploreVolume: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let query: String

    static let builtIn: [Self] = [
        .init(id: "emotion", title: "The human heart", subtitle: "Emotions & feelings", query: "emotion feeling sadness joy fear longing affection"),
        .init(id: "love", title: "Of affection", subtitle: "Love & relationships", query: "love affection intimacy devotion relationship desire"),
        .init(id: "thought", title: "Of thought", subtitle: "Intellect & ideas", query: "thought intellect knowledge reasoning idea understanding"),
        .init(id: "character", title: "Being human", subtitle: "Personality & character", query: "personality character temperament behavior virtue"),
        .init(id: "nature", title: "The natural world", subtitle: "Nature & beauty", query: "nature landscape forest beauty light weather"),
        .init(id: "memory", title: "What remains", subtitle: "Time & memory", query: "time memory past recollection remembrance impermanence"),
        .init(id: "existence", title: "On existence", subtitle: "Philosophy & existence", query: "existence philosophy reality meaning consciousness"),
        .init(id: "expression", title: "The unsaid", subtitle: "Communication & expression", query: "expression speech language articulate communicate"),
        .init(id: "poetry", title: "In verse", subtitle: "Literature & poetry", query: "literature poetry verse literary writing metaphor"),
        .init(id: "growth", title: "Becoming", subtitle: "Ambition & growth", query: "ambition growth aspiration perseverance effort achievement"),
        .init(id: "professional", title: "The art of work", subtitle: "Professional language", query: "work professional business leadership skill judgment")
    ]

    func matches(_ term: String) -> Bool {
        let input = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return true }
        return [title, subtitle, query].contains { $0.localizedCaseInsensitiveContains(input) }
    }

    static func custom(_ query: String) -> Self? {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 240 else { return nil }
        return .init(id: UUID().uuidString, title: clean, subtitle: "Personal volume", query: clean)
    }
}
