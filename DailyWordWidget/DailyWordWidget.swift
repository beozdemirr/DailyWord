import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let word: String
    let meaning: String
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, word: "word", meaning: "kelime")
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        completion(entries().first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .atEnd))
    }

    // Şu anki kelime ve sıradaki değişimler.
    private func entries() -> [WordEntry] {
        let now = Date.now
        let words = WordRepository.load()
        let slots = Planner.load().flatMap { Planner.slots(for: $0) }
        let current = slots.last { $0.date <= now }
        let upcoming = slots.filter { $0.date > now }.prefix(15)

        let result = (Array([current].compactMap { $0 }) + upcoming).compactMap { slot -> WordEntry? in
            guard let word = words.first(where: { $0.id == slot.wordID }) else { return nil }
            return WordEntry(date: slot.date, word: word.englishWord, meaning: word.turkishMeaning)
        }

        if result.isEmpty {
            return [WordEntry(date: now, word: "Veri yok", meaning: "Uygulamayı aç")]
        }
        return result
    }
}

struct DailyWordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyWordWidget", provider: Provider()) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.word).font(.headline)
                Text(entry.meaning).font(.subheadline)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Daily Word")
        .description("Günün kelimesi")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

@main
struct DailyWordWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyWordWidget()
    }
}
