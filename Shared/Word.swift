import Foundation

nonisolated enum CEFRLevel: String, Codable, CaseIterable {
    case a1 = "A1", a2 = "A2", b1 = "B1", b2 = "B2", c1 = "C1", c2 = "C2"
}

// words.json içindeki bir kaydın Swift karşılığı.
// Alan adları JSON anahtarlarıyla birebir aynı olmalı.
nonisolated struct Word: Codable, Identifiable, Hashable {
    let id: Int
    let englishWord: String
    let turkishMeaning: String
    let cefrLevel: CEFRLevel
    let partOfSpeech: String
    let ipa: String
    let exampleSentence1: String
    let exampleTranslation1: String
    let exampleSentence2: String
    let exampleTranslation2: String
}

nonisolated enum WordRepository {
    static func load() -> [Word] {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json") else {
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([Word].self, from: data)
        } catch {
            print("words.json okunamadı: \(error)")
            return []
        }
    }
}
