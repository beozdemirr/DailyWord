import XCTest
@testable import DailyWord

// Seviye filtresi
final class LevelFilterTests: PlannerTestCase {
    func testPlanContainsOnlySelectedLevel() {
        let words = WordRepository.load()
        for level in CEFRLevel.allCases {
            set(level: level)
            AppGroup.defaults?.removeObject(forKey: "plan")
            let allowed = Set(words.filter { $0.cefrLevel == level }.map(\.id))
            let ids = Planner.refresh(words: words, learned: [], now: date(10, 12)).flatMap(\.wordIDs)
            XCTAssertEqual(ids.count, 300, level.rawValue)
            XCTAssertTrue(allowed.isSuperset(of: ids), level.rawValue)
        }
    }

    func testDefaultsAndInvalidLevel() {
        XCTAssertEqual(Planner.level, .b1)
        XCTAssertEqual(Planner.dailyCount, 5)
        XCTAssertEqual(Planner.changeMinutes, 540)
        AppGroup.defaults?.set("X9", forKey: "level")
        XCTAssertEqual(Planner.level, .b1)
    }

    func testLevelChangeStartsTomorrow() {
        let words = makeWords(1...50, .b1) + makeWords(51...100, .c2)
        set(level: .b1)
        let before = Planner.refresh(words: words, learned: [])
        set(level: .c2)
        Planner.dropPlans(includingToday: false)
        let after = Planner.refresh(words: words, learned: [])
        XCTAssertEqual(after.first?.wordIDs, before.first?.wordIDs)
        XCTAssertTrue(after.dropFirst().flatMap(\.wordIDs).allSatisfy { $0 > 50 })
        XCTAssertEqual(after.count, 60)
    }

    func testFirstPlacementTestStartsToday() {
        let words = makeWords(1...50, .b1) + makeWords(51...100, .a1)
        set(level: .b1)
        _ = Planner.refresh(words: words, learned: [])
        set(level: .a1)
        Planner.dropPlans(includingToday: true)
        let ids = Planner.refresh(words: words, learned: []).flatMap(\.wordIDs)
        XCTAssertTrue(ids.allSatisfy { $0 > 50 })
    }

    func testReplacementTodayComesFromLearnedWordsLevel() throws {
        let words = makeWords(1...50, .b1) + makeWords(51...100, .c2)
        set(level: .b1)
        let today = try XCTUnwrap(Planner.refresh(words: words, learned: []).first)
        set(level: .c2)
        Planner.dropPlans(includingToday: false)
        let after = try XCTUnwrap(Planner.refresh(words: words, learned: [today.wordIDs[0]]).first)
        XCTAssertNotEqual(after.wordIDs[0], today.wordIDs[0])
        XCTAssertTrue(after.wordIDs.allSatisfy { $0 <= 50 })
    }

    func testNewLevelStartsTodayWhenLevelIsCompleted() {
        let words = makeWords(1...5, .b1) + makeWords(51...100, .b2)
        set(level: .b1)
        XCTAssertEqual(Planner.refresh(words: words, learned: Set(1...5)).first?.wordIDs, [])
        set(level: .b2)
        Planner.dropPlans(includingToday: false)
        XCTAssertEqual(Planner.refresh(words: words, learned: Set(1...5)).first?.wordIDs.count, 5)
    }
}
