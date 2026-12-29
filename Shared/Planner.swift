import Foundation

// Bir kelime gününde gösterilecek kelimeler.
nonisolated struct DayPlan: Codable {
    let day: Date
    let wordIDs: [Int]
}

// Widget'ta bir kelimenin göründüğü an.
nonisolated struct Slot {
    let date: Date
    let wordID: Int
    let index: Int   // 1, 2, 3...
    let total: Int
}

nonisolated enum Planner {
    // Ayarlar ortak alanda durur; widget da buradan okur.
    static var level: CEFRLevel {
        CEFRLevel(rawValue: AppGroup.defaults?.string(forKey: "level") ?? "") ?? .b1
    }
    static var dailyCount: Int {
        let value = AppGroup.defaults?.integer(forKey: "dailyCount") ?? 0
        return value == 0 ? 5 : value
    }
    // Değişim saati, gece yarısından itibaren dakika (540 = 09:00).
    static var changeMinutes: Int {
        AppGroup.defaults?.object(forKey: "changeMinutes") as? Int ?? 540
    }
    static let activeHours = 15          // değişim saatinden sonraki dönüş süresi
    private static let planKey = "plan"

    // Değişim saatinden önceki saatler bir önceki güne sayılır.
    static func wordDay(for date: Date) -> Date {
        let calendar = Calendar.current
        let shifted = calendar.date(byAdding: .minute, value: -changeMinutes, to: date)!
        return calendar.startOfDay(for: shifted)
    }

    static func load() -> [DayPlan] {
        guard let data = AppGroup.defaults?.data(forKey: planKey),
              let plans = try? JSONDecoder().decode([DayPlan].self, from: data) else { return [] }
        return plans
    }

    // Eksik günleri tamamlar; var olan günlere dokunmaz.
    static func refresh(words: [Word], now: Date = .now) -> [DayPlan] {
        var plans = load()
        let pool = words.filter { $0.cefrLevel == level }.map(\.id)
        guard !pool.isEmpty else { return plans }

        var uses: [Int: Int] = [:]
        for id in plans.flatMap(\.wordIDs) { uses[id, default: 0] += 1 }

        let calendar = Calendar.current
        let today = wordDay(for: now)

        for offset in 0..<60 {
            let day = calendar.date(byAdding: .day, value: offset, to: today)!
            if plans.contains(where: { $0.day == day }) { continue }

            // En az gösterilenler önce, eşit olanlar rastgele sırada.
            let ranked = pool
                .map { (uses[$0] ?? 0, Double.random(in: 0..<1), $0) }
                .sorted { ($0.0, $0.1) < ($1.0, $1.1) }
            let picked = ranked.prefix(dailyCount).map { $0.2 }

            for id in picked { uses[id, default: 0] += 1 }
            plans.append(DayPlan(day: day, wordIDs: picked))
        }

        plans.sort { $0.day < $1.day }
        save(plans)
        return plans
    }

    // Seviye veya sayı değişince eski planı siler; refresh yeniden üretir.
    static func dropPlans(includingToday: Bool) {
        let today = wordDay(for: .now)
        save(load().filter { includingToday ? $0.day < today : $0.day <= today })
    }

    private static func save(_ plans: [DayPlan]) {
        if let data = try? JSONEncoder().encode(plans) {
            AppGroup.defaults?.set(data, forKey: planKey)
        }
    }

    static func slots(for plan: DayPlan) -> [Slot] {
        let start = Calendar.current.date(byAdding: .minute, value: changeMinutes, to: plan.day)!
        let step = Double(activeHours * 3600) / Double(max(plan.wordIDs.count, 1))
        return plan.wordIDs.enumerated().map { i, id in
            Slot(date: start.addingTimeInterval(Double(i) * step),
                 wordID: id, index: i + 1, total: plan.wordIDs.count)
        }
    }

    static func currentSlot(in plans: [DayPlan], at now: Date = .now) -> Slot? {
        plans.flatMap { slots(for: $0) }.last { $0.date <= now }
    }
}
