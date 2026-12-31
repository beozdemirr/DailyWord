import Foundation

// Bir kelime gününde gösterilecek kelimeler.
nonisolated struct DayPlan: Codable {
    let day: Date
    var wordIDs: [Int]             // boşsa seviyede öğrenilecek kelime kalmamıştır
    var swaps: [SlotSwap]? = nil   // o gün öğrenilip yerini bırakan kelimeler
    var pinned: [Int]? = nil       // "Yeniden göster" ile konan kelimeler
}

// Öğrenilen kelimenin günün planındaki eski yeri; "Geri al" bunu kullanır.
nonisolated struct SlotSwap: Codable {
    let index: Int
    let wordID: Int
}

// Widget'ta bir kelimenin göründüğü an.
nonisolated struct Slot {
    let date: Date
    let wordID: Int?   // nil: seviye tamamlandı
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

    // Eksik günleri tamamlar, öğrenilen kelimelerin yerini doldurur; kalan kelimelere dokunmaz.
    static func refresh(words: [Word], learned: Set<Int>, now: Date = .now) -> [DayPlan] {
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

        // Güne girebilecek kelimeler, en uygunu önce.
        func ranked(_ pool: [Int], for day: Date, excluding used: [Int]) -> [Int] {
            // Komşu günlerin kelimeleri sona atılır; havuz yetiyorsa hiç seçilmez.
            let neighbours = [-1, 1].map { calendar.date(byAdding: .day, value: $0, to: day)! }
            let recent = Set(plans.filter { neighbours.contains($0.day) }.flatMap(\.wordIDs))

            // Sonra en az gösterilenler önce, eşit olanlar rastgele sırada.
            return pool
                .filter { !learned.contains($0) && !used.contains($0) }
                .map { (recent.contains($0) ? 1 : 0, uses[$0] ?? 0, Double.random(in: 0..<1), $0) }
                .sorted { ($0.0, $0.1, $0.2) < ($1.0, $1.1, $1.2) }
                .map { $0.3 }
        }

        for offset in 0..<60 {
            let day = calendar.date(byAdding: .day, value: offset, to: today)!

            guard let i = plans.firstIndex(where: { $0.day == day }) else {
                // Seviyede kelime kalmadıysa gün boş kaydedilir.
                let picked = Array(ranked(pool, for: day, excluding: []).prefix(dailyCount))
                for id in picked { uses[id, default: 0] += 1 }
                plans.append(DayPlan(day: day, wordIDs: picked))
                continue
            }

            var ids = plans[i].wordIDs
            if day == today {
                for (index, id) in ids.enumerated() where learned.contains(id) {
                    // Bugünün planı eski seviyeden olabilir; yeni kelime aynı seviyeden gelir.
                    let level = words.first { $0.id == id }?.cefrLevel
                    let sameLevel = words.filter { $0.cefrLevel == level }.map(\.id)
                    // Yeni kelime yoksa öğrenilen kelime gün sonuna kadar yerinde kalır.
                    guard let next = ranked(sameLevel, for: day, excluding: ids).first else { continue }
                    ids[index] = next
                    uses[next, default: 0] += 1
                    plans[i].swaps = (plans[i].swaps ?? []) + [SlotSwap(index: index, wordID: id)]
                }
            } else if ids.count < dailyCount || ids.contains(where: { learned.contains($0) }) {
                // Gelecek günde yeni kelime yoksa öğrenilen kelime çıkar, gün kısalır.
                var candidates = ranked(pool, for: day, excluding: ids)[...]
                func next() -> Int? {
                    guard let id = candidates.popFirst() else { return nil }
                    uses[id, default: 0] += 1
                    return id
                }
                ids = ids.compactMap { learned.contains($0) ? next() : $0 }
                while ids.count < dailyCount, let id = next() { ids.append(id) }
            }
            plans[i].wordIDs = ids
        }

        plans.sort { $0.day < $1.day }
        save(plans)
        return plans
    }

    // Kelime bugün gösteriliyor mu, ya da bugünkü yerini başka kelimeye mi bıraktı?
    static func isInToday(_ wordID: Int, plans: [DayPlan]) -> Bool {
        let today = wordDay(for: .now)
        guard let plan = plans.first(where: { $0.day == today }) else { return false }
        return plan.wordIDs.contains(wordID)
            || (plan.swaps ?? []).contains { $0.wordID == wordID }
    }

    // "Geri al": kelimeyi bugünkü saat dilimine döndürür. Bugün yeri yoksa false.
    static func restoreToday(_ wordID: Int) -> Bool {
        var plans = load()
        let today = wordDay(for: .now)
        guard let i = plans.firstIndex(where: { $0.day == today }) else { return false }
        if plans[i].wordIDs.contains(wordID) { return true }

        let swaps = plans[i].swaps ?? []
        guard let position = swaps.firstIndex(where: { $0.wordID == wordID }) else { return false }
        let index = swaps[position].index
        guard plans[i].wordIDs.indices.contains(index) else { return false }

        plans[i].wordIDs[index] = wordID
        // Aynı yerdeki sonraki değişimler artık geçersiz.
        plans[i].swaps = swaps.enumerated()
            .filter { $0.offset < position || $0.element.index != index }
            .map(\.element)
        save(plans)
        return true
    }

    // "Yeniden göster": kelimeyi yarının planına koyar. Yarın yeniden
    // gösterilecek kelimelerle doluysa sonraki ilk uygun güne geçer.
    static func showSoon(_ wordID: Int) -> [DayPlan] {
        var plans = load()
        let today = wordDay(for: .now)
        for i in plans.indices where plans[i].day > today {
            let pinned = plans[i].pinned ?? []
            if !plans[i].wordIDs.contains(wordID) {
                if plans[i].wordIDs.count < dailyCount {
                    plans[i].wordIDs.append(wordID)
                } else if let slot = plans[i].wordIDs.lastIndex(where: { !pinned.contains($0) }) {
                    plans[i].wordIDs[slot] = wordID
                } else {
                    continue
                }
            }
            plans[i].pinned = pinned + [wordID]
            break
        }
        save(plans)
        return plans
    }

    // Seviye veya sayı değişince eski planı siler; refresh yeniden üretir.
    // Bugün boşsa (seviye tamamlandıysa) yeni seviye bugünden başlar.
    static func dropPlans(includingToday: Bool) {
        let today = wordDay(for: .now)
        save(load().filter {
            $0.day < today || ($0.day == today && !includingToday && !$0.wordIDs.isEmpty)
        })
    }

    private static func save(_ plans: [DayPlan]) {
        if let data = try? JSONEncoder().encode(plans) {
            AppGroup.defaults?.set(data, forKey: planKey)
        }
    }

    static func slots(for plan: DayPlan) -> [Slot] {
        let start = Calendar.current.date(byAdding: .minute, value: changeMinutes, to: plan.day)!
        guard !plan.wordIDs.isEmpty else {
            return [Slot(date: start, wordID: nil, index: 0, total: 0)]
        }
        let step = Double(activeHours * 3600) / Double(plan.wordIDs.count)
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
