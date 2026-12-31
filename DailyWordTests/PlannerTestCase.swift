import XCTest
@testable import DailyWord

// Her test boş ve ayrı bir kayıt alanıyla başlar; uygulamanın kendi planı değişmez.
class PlannerTestCase: XCTestCase {
    private let suite = "DailyWordTests"
    private var original: UserDefaults?

    override func setUp() {
        super.setUp()
        original = AppGroup.defaults
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AppGroup.defaults = defaults
    }

    override func tearDown() {
        AppGroup.defaults?.removePersistentDomain(forName: suite)
        AppGroup.defaults = original
        super.tearDown()
    }

    func set(level: CEFRLevel = .b1, count: Int = 5, minutes: Int = 540) {
        AppGroup.defaults?.set(level.rawValue, forKey: "level")
        AppGroup.defaults?.set(count, forKey: "dailyCount")
        AppGroup.defaults?.set(minutes, forKey: "changeMinutes")
    }

    // Verilen id'lerle sahte kelimeler
    func makeWords(_ ids: ClosedRange<Int>, _ level: CEFRLevel = .b1) -> [Word] {
        ids.map {
            Word(id: $0, englishWord: "word\($0)", turkishMeaning: "anlam\($0)", cefrLevel: level,
                 partOfSpeech: "isim", ipa: "/w/", exampleSentence1: "a", exampleTranslation1: "a",
                 exampleSentence2: "b", exampleTranslation2: "b")
        }
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute))!
    }

    func plan(_ plans: [DayPlan], _ offset: Int, from now: Date) -> DayPlan? {
        let day = Calendar.current.date(byAdding: .day, value: offset, to: Planner.wordDay(for: now))
        return plans.first { $0.day == day }
    }
}
