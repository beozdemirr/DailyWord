import SwiftUI
import Charts

// MARK: - Hesap

struct Stats {
    struct Day: Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }

    struct Game {
        var played = 0
        var correct = 0
        var total = 0
        var percent: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
    }

    var streak = 0
    var longestStreak = 0
    var isActiveToday = false
    var week: [Day] = []                // son 7 gün, bugün en sonda
    var games: [GameKind: Game] = [:]

    init() {}

    init(learnDates: [Date], reviewDates: [Date], results: [GameResult], now: Date = .now) {
        let calendar = Calendar.current
        func day(_ date: Date, plus days: Int) -> Date {
            calendar.date(byAdding: .day, value: days, to: date)!
        }

        // Günler değişim saatinde başlar.
        let today = Planner.wordDay(for: now)
        let learnDays = learnDates.map { Planner.wordDay(for: $0) }
        let activeDays = Set(learnDays
            + reviewDates.map { Planner.wordDay(for: $0) }
            + results.map { Planner.wordDay(for: $0.date) })

        // Bugün henüz boşsa seri dünden sayılır; gün bitene kadar bozulmaz.
        isActiveToday = activeDays.contains(today)
        var cursor = isActiveToday ? today : day(today, plus: -1)
        while activeDays.contains(cursor) {
            streak += 1
            cursor = day(cursor, plus: -1)
        }

        var run = 0
        var previous: Date?
        for date in activeDays.sorted() {
            if let previous, day(previous, plus: 1) == date { run += 1 } else { run = 1 }
            longestStreak = max(longestStreak, run)
            previous = date
        }

        week = (-6...0).map { offset in
            let date = day(today, plus: offset)
            return Day(date: date, count: learnDays.filter { $0 == date }.count)
        }

        for result in results {
            guard let kind = GameKind(rawValue: result.game) else { continue }
            games[kind, default: Game()].played += 1
            games[kind, default: Game()].correct += result.correct
            games[kind, default: Game()].total += result.total
        }
    }
}

// MARK: - İstatistik ekranı

struct StatsView: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                streakCard
                counts
                week
                games
            }
            .padding(20)
        }
        .background(Theme.page)
        .navigationTitle("İstatistik")
    }

    private var streakCard: some View {
        let stats = store.stats
        return HStack(spacing: 16) {
            Image(systemName: "flame.fill")
                .font(.title)
                .foregroundStyle(Theme.badgeInk)
                .frame(width: 60, height: 60)
                .background(Theme.badge, in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 4) {
                Text("\(stats.streak) gün seri")
                    .font(.system(.title, design: .rounded).bold())
                Text("En uzun: \(stats.longestStreak) gün").foregroundStyle(Theme.brandSoft)
                if !stats.isActiveToday {
                    Text("Bugün için bir kelime öğren, tekrar yap veya oyna.")
                        .font(.footnote).foregroundStyle(Theme.brandSoft)
                }
            }
            Spacer(minLength: 0)
        }
        .panel(Theme.brand, ink: .white)
    }

    private var counts: some View {
        let statuses = store.learned.values.map(\.status)
        let known = statuses.filter { $0 == .known }.count
        let forgotten = statuses.filter { $0 == .forgotten }.count
        return HStack(spacing: 10) {
            countBox(statuses.count, "Öğrenilen", fill: Theme.row, ink: Theme.ink)
            countBox(known, "Biliniyor", fill: Theme.correct, ink: Theme.correctInk)
            if forgotten > 0 {
                countBox(forgotten, "Unutulan", fill: Theme.wrong, ink: Theme.wrongInk)
            }
        }
    }

    private func countBox(_ value: Int, _ title: String, fill: Color, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)").font(.system(.title, design: .rounded).bold())
            Text(title).font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var week: some View {
        let days = store.stats.week
        let total = days.map(\.count).reduce(0, +)
        HStack {
            Text("Son 7 gün").font(.title3.bold())
            Spacer()
            Text("\(total) kelime").foregroundStyle(.secondary)
        }
        .padding(.top, 8)

        if total == 0 {
            Text("Son 7 günde öğrenilen kelime yok.")
                .foregroundStyle(.secondary)
                .softBox()
        } else {
            Chart(days) { day in
                BarMark(x: .value("Gün", weekday(day.date)),
                        y: .value("Kelime", day.count),
                        width: .ratio(0.6))
                    .foregroundStyle(Theme.tint)
                    .cornerRadius(6)
                    .annotation(position: .top) {
                        Text("\(day.count)").font(.caption).foregroundStyle(.secondary)
                    }
            }
            .chartYAxis(.hidden)
            .frame(height: 180)
            .softBox()
        }
    }

    private func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "tr_TR")))
    }

    @ViewBuilder
    private var games: some View {
        Text("Oyun başarısı").font(.title3.bold()).padding(.top, 8)
        ForEach(GameKind.allCases) { kind in
            let game = store.stats.games[kind]
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(kind.title).fontWeight(.semibold)
                    Spacer()
                    if let game {
                        Text(verbatim: "%\(game.percent) · \(game.played) oyun").foregroundStyle(.secondary)
                    } else {
                        Text("Henüz oynanmadı").foregroundStyle(.secondary)
                    }
                }
                if let game {
                    ProgressView(value: Double(game.percent), total: 100)
                        .tint(Theme.gameBar)
                        .scaleEffect(y: 2)
                        .accessibilityHidden(true)
                }
            }
            .softBox()
        }
    }
}
