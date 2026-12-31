import XCTest
@testable import DailyWord

// JSON verisi
final class WordDataTests: XCTestCase {
    private var words: [Word] = []

    override func setUpWithError() throws {
        // Repository hatayı yutup boş liste döndürür; burada hatanın kendisi görünsün.
        let url = try XCTUnwrap(Bundle.main.url(forResource: "words", withExtension: "json"))
        words = try JSONDecoder().decode([Word].self, from: Data(contentsOf: url))
    }

    func testRepositoryLoadsAllWords() {
        XCTAssertEqual(words.count, 1000)
        XCTAssertEqual(WordRepository.load(), words)
    }

    func testIDsAreUniqueAndUnchanged() {
        XCTAssertEqual(words.map(\.id).sorted(), Array(1...1000))
        // Kayıtlı planlar id tutar: ilk kelimeler yer değiştirmemeli.
        XCTAssertEqual(words.first { $0.id == 1 }?.englishWord, "improve")
        XCTAssertEqual(words.first { $0.id == 2 }?.englishWord, "reliable")
    }

    func testLevelCounts() {
        let counts = Dictionary(grouping: words, by: \.cefrLevel).mapValues(\.count)
        XCTAssertEqual(counts, [.a1: 150, .a2: 200, .b1: 250, .b2: 200, .c1: 120, .c2: 80])
    }

    func testFieldsAreFilledAndTrimmed() {
        for word in words {
            for text in [word.englishWord, word.turkishMeaning, word.partOfSpeech, word.exampleSentence1,
                         word.exampleTranslation1, word.exampleSentence2, word.exampleTranslation2] {
                XCTAssertFalse(text.isEmpty, "id \(word.id)")
                XCTAssertEqual(text, text.trimmingCharacters(in: .whitespacesAndNewlines), "id \(word.id)")
            }
            XCTAssertTrue(word.ipa.count > 2 && word.ipa.hasPrefix("/") && word.ipa.hasSuffix("/"), "id \(word.id)")
            XCTAssertNotEqual(word.exampleSentence1, word.exampleSentence2, "id \(word.id)")
        }
    }

    func testNoDuplicateEntries() {
        let keys = words.map { "\($0.englishWord.lowercased())|\($0.partOfSpeech)" }
        let repeated = Dictionary(grouping: keys, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
        XCTAssertEqual(repeated, [])
    }

    func testBrokenRecordsAreRejected() {
        let missing = Data(#"[{"id": 1, "englishWord": "x"}]"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode([Word].self, from: missing))
        XCTAssertNil(CEFRLevel(rawValue: "b1"))
    }
}
