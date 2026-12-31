import Foundation
import Observation
import SwiftData
import WidgetKit

// Öğrenilen bir kelimenin kalıcı kaydı. Kaydı olmayan kelime "Yeni"dir.
@Model
final class WordProgress {
    @Attribute(.unique) var wordID: Int
    var learnedAt: Date
    // Tekrar bilgisi. Varsayılan değerler eski kayıtların bozulmadan açılmasını sağlar.
    var step: Int = 0              // ReviewRule.intervals içindeki sıra
    var reviewedAt: Date? = nil    // son tekrar; nil: henüz tekrar edilmedi
    var forgotten: Bool = false    // son tekrarda bilinemedi

    init(wordID: Int, learnedAt: Date) {
        self.wordID = wordID
        self.learnedAt = learnedAt
    }
}

// Kelimenin öğrenildiği gün. "Yeniden göster" WordProgress'i siler, bunu silmez;
// böylece geçmiş günlerin grafiği ve seri değişmez.
@Model
final class LearnLog {
    var wordID: Int
    var date: Date

    init(wordID: Int, date: Date) {
        self.wordID = wordID
        self.date = date
    }
}

// Verilen her tekrar cevabı; istatistikler bunu kullanır.
@Model
final class ReviewLog {
    var wordID: Int
    var date: Date
    var isCorrect: Bool

    init(wordID: Int, date: Date, isCorrect: Bool) {
        self.wordID = wordID
        self.date = date
        self.isCorrect = isCorrect
    }
}

// Bitirilen her oyunun sonucu; istatistikler bunu kullanır.
@Model
final class GameResult {
    var game: String       // GameKind
    var source: String     // GameSource
    var correct: Int
    var total: Int
    var points: Int
    var date: Date

    init(game: String, source: String, correct: Int, total: Int, points: Int, date: Date) {
        self.game = game
        self.source = source
        self.correct = correct
        self.total = total
        self.points = points
        self.date = date
    }
}

enum WordStatus: String, CaseIterable {
    case new = "Yeni", learned = "Öğrenildi", known = "Biliniyor", forgotten = "Unutuldu"

    var icon: String? {
        switch self {
        case .new: nil
        case .learned: "checkmark.circle.fill"
        case .known: "checkmark.seal.fill"
        case .forgotten: "exclamationmark.circle"
        }
    }
}

enum ReviewRule {
    static let intervals = [1, 3, 7, 14, 30, 60]   // gün
    static let knownStep = 4                       // 30 günlük aralık
}

// Öğrenilmiş bir kelimenin ekranlarda kullanılan durumu.
struct Learning {
    let learnedAt: Date
    let nextReview: Date   // kelime günü
    let status: WordStatus

    init(_ record: WordProgress) {
        learnedAt = record.learnedAt
        let days = ReviewRule.intervals[min(max(record.step, 0), ReviewRule.intervals.count - 1)]
        let last = Planner.wordDay(for: record.reviewedAt ?? record.learnedAt)
        nextReview = Calendar.current.date(byAdding: .day, value: days, to: last)!
        status = record.forgotten ? .forgotten
            : record.step >= ReviewRule.knownStep ? .known : .learned
    }

    // Kaçırılan tekrarlar kaybolmaz, bekler.
    var isDue: Bool { nextReview <= Planner.wordDay(for: .now) }
}

// Kelimeler, plan ve öğrenme kayıtları; bütün ekranlar buradan okur.
@MainActor
@Observable
final class WordStore {
    let words = WordRepository.load()
    private(set) var plans: [DayPlan] = []
    private(set) var learned: [Int: Learning] = [:]   // kelime id'si → durumu
    private(set) var stats = Stats()
    private(set) var lastLearned: Word?           // Bugün ekranındaki "Geri al" satırı

    @ObservationIgnored private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() {
        do {
            // Kayıt uygulamanın kendi alanında durur; widget yalnızca planı okur.
            container = try ModelContainer(
                for: WordProgress.self, ReviewLog.self, GameResult.self, LearnLog.self,
                configurations: ModelConfiguration(groupContainer: .none)
            )
            try loadLearned()
            try addMissingLearnLogs()
        } catch {
            // Boş kayıtla sürdürmek öğrenilenleri plana geri sokardı.
            fatalError("Öğrenme kayıtları açılamadı: \(error)")
        }
    }

    func word(_ id: Int) -> Word? {
        words.first { $0.id == id }
    }

    // 0: bugün, 1: yarın
    func words(forDayOffset offset: Int) -> [Word] {
        let day = Calendar.current.date(byAdding: .day, value: offset, to: Planner.wordDay(for: .now))!
        let ids = plans.first { $0.day == day }?.wordIDs ?? []
        return ids.compactMap { word($0) }
    }

    func isLearned(_ word: Word) -> Bool {
        learned[word.id] != nil
    }

    func status(_ word: Word) -> WordStatus {
        learned[word.id]?.status ?? .new
    }

    // Tekrar zamanı gelen kelimeler, en çok bekleyen önce.
    var dueWords: [Word] {
        learned.filter { $0.value.isDue }
            .sorted { ($0.value.nextReview, $0.key) < ($1.value.nextReview, $1.key) }
            .compactMap { word($0.key) }
    }

    // Kelime bugünkü saat dilimine geri konabilir mi?
    func canUndo(_ word: Word) -> Bool {
        isLearned(word) && Planner.isInToday(word.id, plans: plans)
    }

    // Planı tamamlar ve widget'ı yeniler.
    func refresh() {
        // Değişim saati ayarı tekrar günlerini de etkiler.
        do { try loadLearned() } catch { print("Öğrenme kayıtları okunamadı: \(error)") }
        plans = Planner.refresh(words: words, learned: Set(learned.keys))
        WidgetCenter.shared.reloadAllTimelines()
        loadStats()
    }

    func learn(_ word: Word) {
        guard !isLearned(word) else { return }
        let record = WordProgress(wordID: word.id, learnedAt: .now)
        context.insert(record)
        context.insert(LearnLog(wordID: word.id, date: record.learnedAt))
        guard save() else { return }
        learned[word.id] = Learning(record)
        lastLearned = word
        refresh()
    }

    // Kelime bugün öğrenildiyse aynı saate, değilse yarının planına döner.
    func showAgain(_ word: Word) {
        let id = word.id
        do {
            let records = FetchDescriptor<WordProgress>(predicate: #Predicate { $0.wordID == id })
            for record in try context.fetch(records) { context.delete(record) }
            // Aynı gün geri alınan öğrenme istatistikte sayılmaz.
            let logs = FetchDescriptor<LearnLog>(predicate: #Predicate { $0.wordID == id })
            let today = Planner.wordDay(for: .now)
            for log in try context.fetch(logs) where Planner.wordDay(for: log.date) == today {
                context.delete(log)
            }
        } catch {
            print("Öğrenme kaydı okunamadı: \(error)")
            return
        }
        guard save() else { return }
        learned[id] = nil
        if lastLearned?.id == id { lastLearned = nil }

        let restored = Planner.restoreToday(id)
        refresh()
        // Günlük plan başka seviyeden kelime almaz.
        if !restored, word.cefrLevel == Planner.level {
            plans = Planner.showSoon(id)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    // Tekrar cevabı: bilinen kelime sonraki aralığa geçer, bilinemeyen 1 güne döner.
    // Kayıt yazılamazsa false.
    func answer(_ word: Word, isCorrect: Bool) -> Bool {
        let id = word.id
        let now = Date.now
        do {
            let records = FetchDescriptor<WordProgress>(predicate: #Predicate { $0.wordID == id })
            // Kelime bu arada "Yeniden göster" ile çıkarıldıysa kaydedilecek bir şey yok.
            guard let record = try context.fetch(records).first else { return true }
            record.step = isCorrect ? min(record.step + 1, ReviewRule.intervals.count - 1) : 0
            record.forgotten = !isCorrect
            record.reviewedAt = now
            context.insert(ReviewLog(wordID: id, date: now, isCorrect: isCorrect))
            guard save() else { return false }
            learned[id] = Learning(record)
            loadStats()
            return true
        } catch {
            print("Öğrenme kaydı okunamadı: \(error)")
            return false
        }
    }

    // Oyunda bilinemeyen öğrenilmiş kelime 1 güne döner. Öğrenilmemiş kelimeye dokunulmaz.
    func miss(_ word: Word) {
        guard isLearned(word) else { return }
        let id = word.id
        do {
            let records = FetchDescriptor<WordProgress>(predicate: #Predicate { $0.wordID == id })
            guard let record = try context.fetch(records).first else { return }
            record.step = 0
            record.forgotten = true
            record.reviewedAt = .now
            if save() { learned[id] = Learning(record) }
        } catch {
            print("Öğrenme kaydı okunamadı: \(error)")
        }
    }

    func saveGame(_ kind: GameKind, source: GameSource, correct: Int, total: Int, points: Int) {
        context.insert(GameResult(game: kind.rawValue, source: source.rawValue,
                                  correct: correct, total: total, points: points, date: .now))
        if save() { loadStats() }
    }

    private func loadStats() {
        do {
            stats = Stats(learnDates: try context.fetch(FetchDescriptor<LearnLog>()).map(\.date),
                          reviewDates: try context.fetch(FetchDescriptor<ReviewLog>()).map(\.date),
                          results: try context.fetch(FetchDescriptor<GameResult>()))
        } catch {
            print("İstatistikler okunamadı: \(error)")
        }
    }

    // LearnLog'dan önce öğrenilen kelimelerin gününü tamamlar.
    private func addMissingLearnLogs() throws {
        let logged = Set(try context.fetch(FetchDescriptor<LearnLog>()).map(\.wordID))
        for (id, learning) in learned where !logged.contains(id) {
            context.insert(LearnLog(wordID: id, date: learning.learnedAt))
        }
        try context.save()
    }

    private func loadLearned() throws {
        var result: [Int: Learning] = [:]
        for record in try context.fetch(FetchDescriptor<WordProgress>()) {
            result[record.wordID] = Learning(record)
        }
        learned = result
    }

    private func save() -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            print("Öğrenme kaydı yazılamadı: \(error)")
            return false
        }
    }
}
