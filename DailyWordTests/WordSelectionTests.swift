import XCTest
@testable import DailyWord

// Günlük kelime seçimi, öğrenilenler ve geri alma
final class WordSelectionTests: PlannerTestCase {
    private var now: Date { date(10, 12) }

    func testPlansSixtyDaysWithDailyCount() {
        set(count: 7)
        let plans = Planner.refresh(words: makeWords(1...100), learned: [], now: now)
        XCTAssertEqual(plans.count, 60)
        XCTAssertTrue(plans.allSatisfy { $0.wordIDs.count == 7 && Set($0.wordIDs).count == 7 })
        XCTAssertEqual(plans.map(\.day), plans.map(\.day).sorted())
        XCTAssertEqual(plans.first?.day, Planner.wordDay(for: now))
    }

    func testConsecutiveDaysShareNoWords() {
        set()
        let plans = Planner.refresh(words: makeWords(1...15), learned: [], now: now)
        for (a, b) in zip(plans, plans.dropFirst()) {
            XCTAssertTrue(Set(a.wordIDs).isDisjoint(with: b.wordIDs), "\(a.day)")
        }
    }

    func testEveryWordIsShownBeforeRepeating() {
        set()
        let plans = Planner.refresh(words: makeWords(1...50), learned: [], now: now)
        XCTAssertEqual(Set(plans.prefix(10).flatMap(\.wordIDs)).count, 50)
    }

    func testRefreshKeepsExistingDaysAndIsSaved() {
        set()
        let words = makeWords(1...100)
        let first = Planner.refresh(words: words, learned: [], now: now)
        let nextDay = Planner.refresh(words: words, learned: [], now: date(11, 12))
        XCTAssertEqual(nextDay.prefix(60).map(\.wordIDs), first.map(\.wordIDs))
        XCTAssertEqual(nextDay.count, 61)
        XCTAssertEqual(Planner.load().map(\.wordIDs), nextDay.map(\.wordIDs))
    }

    func testChangedWordListReplansFutureOnly() {
        set()
        let first = Planner.refresh(words: makeWords(1...50), learned: [], now: now)
        let second = Planner.refresh(words: makeWords(1...200), learned: [], now: now)
        XCTAssertEqual(second[0].wordIDs, first[0].wordIDs)
        XCTAssertTrue(second.dropFirst().flatMap(\.wordIDs).contains { $0 > 50 })
    }

    func testOldPlansWithoutNewFieldsStillLoad() throws {
        set()
        let day = Planner.wordDay(for: now).timeIntervalSinceReferenceDate
        AppGroup.defaults?.set(Data(#"[{"day": \#(day), "wordIDs": [3, 1, 2]}]"#.utf8), forKey: "plan")
        XCTAssertEqual(Planner.load().first?.wordIDs, [3, 1, 2])
        let plans = Planner.refresh(words: makeWords(1...50), learned: [], now: now)
        XCTAssertEqual(plans.first?.wordIDs, [3, 1, 2])
    }

    func testLearnedWordIsReplacedInSameSlotAndLeavesFuture() {
        set()
        let words = makeWords(1...100)
        let before = Planner.refresh(words: words, learned: [], now: now)
        let id = before[0].wordIDs[2]
        let after = Planner.refresh(words: words, learned: [id], now: now)

        XCTAssertFalse(after.flatMap(\.wordIDs).contains(id))
        for index in [0, 1, 3, 4] {
            XCTAssertEqual(after[0].wordIDs[index], before[0].wordIDs[index])
        }
        XCTAssertEqual(Set(after[0].wordIDs).count, 5)
        for (a, b) in zip(before, after).dropFirst() {
            // Gelecekte yalnızca öğrenilenin yeri değişir.
            for (old, new) in zip(a.wordIDs, b.wordIDs) where old != id { XCTAssertEqual(old, new) }
            XCTAssertEqual(b.wordIDs.count, 5)
        }
    }

    func testLearnedWordStaysTodayWhenNothingIsLeft() {
        set()
        let words = makeWords(1...5)
        let before = Planner.refresh(words: words, learned: [], now: now)
        let after = Planner.refresh(words: words, learned: [1], now: now)
        XCTAssertEqual(after[0].wordIDs, before[0].wordIDs)
        XCTAssertTrue(after.dropFirst().allSatisfy { Set($0.wordIDs) == [2, 3, 4, 5] })
    }

    func testCompletedLevelGivesEmptyDays() {
        set()
        let words = makeWords(1...5)
        _ = Planner.refresh(words: words, learned: [], now: now)
        let plans = Planner.refresh(words: words, learned: Set(1...5), now: now)
        XCTAssertTrue(plans.dropFirst().allSatisfy { $0.wordIDs.isEmpty })
        let slot = Planner.currentSlot(in: plans, at: date(11, 12))
        XCTAssertNotNil(slot)
        XCTAssertNil(slot?.wordID)
    }

    // Aşağıdakiler gerçek "bugün"ü kullanan işlemler.

    func testUndoReturnsWordToSameSlot() throws {
        set()
        let words = makeWords(1...100)
        let before = Planner.refresh(words: words, learned: [])
        let id = try XCTUnwrap(before.first).wordIDs[1]
        let learned = Planner.refresh(words: words, learned: [id])
        XCTAssertTrue(Planner.isInToday(id, plans: learned))
        XCTAssertTrue(Planner.restoreToday(id))
        XCTAssertEqual(Planner.refresh(words: words, learned: []).first?.wordIDs, before.first?.wordIDs)
        XCTAssertFalse(Planner.restoreToday(999))
    }

    func testShowAgainPutsEveryWordIntoTomorrow() {
        set()
        let words = makeWords(1...100)
        let plans = Planner.refresh(words: words, learned: [])
        let near = Set(plans.prefix(2).flatMap(\.wordIDs))
        let ids = words.map(\.id).filter { !near.contains($0) }.prefix(3)
        for id in ids { _ = Planner.showSoon(id) }
        let tomorrow = Planner.load()[1].wordIDs
        XCTAssertTrue(ids.allSatisfy { tomorrow.contains($0) })
        XCTAssertEqual(tomorrow.count, 5)
        XCTAssertEqual(Set(tomorrow).count, 5)
    }
}
