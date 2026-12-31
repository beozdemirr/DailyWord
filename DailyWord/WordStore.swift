import Foundation
import Observation
import SwiftData
import WidgetKit

// Öğrenilen bir kelimenin kalıcı kaydı. Kaydı olmayan kelime "Yeni"dir.
@Model
final class WordProgress {
    @Attribute(.unique) var wordID: Int
    var learnedAt: Date

    init(wordID: Int, learnedAt: Date) {
        self.wordID = wordID
        self.learnedAt = learnedAt
    }
}

// Kelimeler, plan ve öğrenme kayıtları; bütün ekranlar buradan okur.
@MainActor
@Observable
final class WordStore {
    let words = WordRepository.load()
    private(set) var plans: [DayPlan] = []
    private(set) var learned: [Int: Date] = [:]   // kelime id'si → öğrenme tarihi
    private(set) var lastLearned: Word?           // Bugün ekranındaki "Geri al" satırı

    @ObservationIgnored private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() {
        do {
            // Kayıt uygulamanın kendi alanında durur; widget yalnızca planı okur.
            container = try ModelContainer(
                for: WordProgress.self,
                configurations: ModelConfiguration(groupContainer: .none)
            )
            for record in try container.mainContext.fetch(FetchDescriptor<WordProgress>()) {
                learned[record.wordID] = record.learnedAt
            }
        } catch {
            // Boş kayıtla sürdürmek öğrenilenleri plana geri sokardı.
            fatalError("Öğrenme kayıtları açılamadı: \(error)")
        }
    }

    func word(_ id: Int) -> Word? {
        words.first { $0.id == id }
    }

    func isLearned(_ word: Word) -> Bool {
        learned[word.id] != nil
    }

    // Kelime bugünkü saat dilimine geri konabilir mi?
    func canUndo(_ word: Word) -> Bool {
        isLearned(word) && Planner.isInToday(word.id, plans: plans)
    }

    // Planı tamamlar ve widget'ı yeniler.
    func refresh() {
        plans = Planner.refresh(words: words, learned: Set(learned.keys))
        WidgetCenter.shared.reloadAllTimelines()
    }

    func learn(_ word: Word) {
        guard !isLearned(word) else { return }
        let now = Date.now
        context.insert(WordProgress(wordID: word.id, learnedAt: now))
        guard save() else { return }
        learned[word.id] = now
        lastLearned = word
        refresh()
    }

    // Kelime bugün öğrenildiyse aynı saate, değilse yarının planına döner.
    func showAgain(_ word: Word) {
        let id = word.id
        do {
            let records = FetchDescriptor<WordProgress>(predicate: #Predicate { $0.wordID == id })
            for record in try context.fetch(records) { context.delete(record) }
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
