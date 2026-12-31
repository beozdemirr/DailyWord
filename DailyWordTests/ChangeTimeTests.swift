import XCTest
@testable import DailyWord

// Değişim saati ve kelimelerin saat dilimleri
final class ChangeTimeTests: PlannerTestCase {
    private func hours(_ plan: DayPlan) -> [String] {
        Planner.slots(for: plan).map {
            let parts = Calendar.current.dateComponents([.day, .hour, .minute], from: $0.date)
            return String(format: "%d %02d:%02d", parts.day!, parts.hour!, parts.minute!)
        }
    }

    func testWordDayStartsAtChangeTime() {
        set(minutes: 540)
        XCTAssertEqual(Planner.wordDay(for: date(10, 8, 59)), date(9, 0))
        XCTAssertEqual(Planner.wordDay(for: date(10, 9, 0)), date(10, 0))
        XCTAssertEqual(Planner.wordDay(for: date(11, 1, 0)), date(10, 0))
    }

    func testWordDayWithOtherChangeTimes() {
        set(minutes: 0)
        XCTAssertEqual(Planner.wordDay(for: date(10, 0, 0)), date(10, 0))
        set(minutes: 23 * 60 + 30)
        XCTAssertEqual(Planner.wordDay(for: date(10, 23, 29)), date(9, 0))
        XCTAssertEqual(Planner.wordDay(for: date(10, 23, 30)), date(10, 0))
    }

    func testSlotsSplitFifteenHours() {
        set(minutes: 540)
        XCTAssertEqual(hours(DayPlan(day: date(10, 0), wordIDs: [1, 2, 3, 4, 5])),
                       ["10 09:00", "10 12:00", "10 15:00", "10 18:00", "10 21:00"])
        XCTAssertEqual(hours(DayPlan(day: date(10, 0), wordIDs: [1])), ["10 09:00"])
        XCTAssertEqual(hours(DayPlan(day: date(10, 0), wordIDs: Array(1...10))).last, "10 22:30")
    }

    func testLateChangeTimeContinuesAfterMidnight() {
        set(minutes: 20 * 60)
        XCTAssertEqual(hours(DayPlan(day: date(10, 0), wordIDs: [1, 2, 3])),
                       ["10 20:00", "11 01:00", "11 06:00"])
    }

    func testSlotNumbers() {
        set()
        let slots = Planner.slots(for: DayPlan(day: date(10, 0), wordIDs: [7, 8, 9]))
        XCTAssertEqual(slots.map(\.wordID), [7, 8, 9])
        XCTAssertEqual(slots.map(\.index), [1, 2, 3])
        XCTAssertTrue(slots.allSatisfy { $0.total == 3 })
    }

    func testCurrentWordChangesExactlyOnTime() {
        set()
        let plans = [DayPlan(day: date(10, 0), wordIDs: [1, 2, 3, 4, 5]),
                     DayPlan(day: date(11, 0), wordIDs: [6, 7, 8, 9, 10])]
        func word(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Int? {
            Planner.currentSlot(in: plans, at: date(day, hour, minute))?.wordID
        }
        XCTAssertNil(word(10, 8, 59))
        XCTAssertEqual(word(10, 9), 1)
        XCTAssertEqual(word(10, 11, 59), 1)
        XCTAssertEqual(word(10, 12), 2)
        // Son kelime ertesi değişim saatine kadar kalır.
        XCTAssertEqual(word(11, 3), 5)
        XCTAssertEqual(word(11, 8, 59), 5)
        XCTAssertEqual(word(11, 9), 6)
    }

    func testIntervalText() {
        XCTAssertEqual(Planner.intervalText(count: 1), "Günde bir kez")
        XCTAssertEqual(Planner.intervalText(count: 5), "3 saatte bir")
        XCTAssertEqual(Planner.intervalText(count: 6), "2 saat 30 dakikada bir")
        // Saat sıfırken "0 saat" yazmamalı.
        for count in 1...10 { XCTAssertFalse(Planner.intervalText(count: count).hasPrefix("0 saat")) }
    }
}
