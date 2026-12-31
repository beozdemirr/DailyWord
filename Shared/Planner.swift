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
    private static let poolKey = "planPool"   // planın üretildiği kelime havuzu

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

        let calendar = Calendar.current
        let today = wordDay(for: now)

        // Kelime listesi değiştiyse gelecek günler yeniden planlanır; bugün ve geçmiş kalır.
        let sortedPool = pool.sorted()
        if AppGroup.defaults?.array(forKey: poolKey) as? [Int] != sortedPool {
            plans.removeAll { $0.day > today }
            AppGroup.defaults?.set(sortedPool, forKey: poolKey)
        }

        var uses: [Int: Int] = [:]
        for id in plans.flatMap(\.wordIDs) { uses[id, default: 0] += 1 }

        for offset in 0..<60 {
            let day = calendar.date(byAdding: .day, value: offset, to: today)!
            if plans.contains(where: { $0.day == day }) { continue }

            // Komşu günlerin kelimeleri sona atılır; havuz yetiyorsa hiç seçilmez.
            let neighbours = [-1, 1].map { calendar.date(byAdding: .day, value: $0, to: day)! }
            let recent = Set(plans.filter { neighbours.contains($0.day) }.flatMap(\.wordIDs))

            // Sonra en az gösterilenler önce, eşit olanlar rastgele sırada.
            let ranked = pool
                .map { (recent.contains($0) ? 1 : 0, uses[$0] ?? 0, Double.random(in: 0..<1), $0) }
                .sorted { ($0.0, $0.1, $0.2) < ($1.0, $1.1, $1.2) }
            let picked = ranked.prefix(dailyCount).map { $0.3 }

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

    // Ayarlar'da gösterilen aralık: "2 saat 30 dakikada bir".
    static func intervalText(count: Int) -> String {
        guard count > 1 else { return "Günde bir kez" }
        let minutes = Int((Double(activeHours * 60) / Double(count)).rounded())
        let (hours, rest) = (minutes / 60, minutes % 60)
        return rest == 0 ? "\(hours) saatte bir" : "\(hours) saat \(rest) dakikada bir"
    }

    static func currentSlot(in plans: [DayPlan], at now: Date = .now) -> Slot? {
        plans.flatMap { slots(for: $0) }.last { $0.date <= now }
    }
}
