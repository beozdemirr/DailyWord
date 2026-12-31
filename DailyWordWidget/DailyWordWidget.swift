import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let word: String
    let meaning: String
    var caption = ""          // "B1 · 2 / 5"
    var wordID: Int? = nil
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, word: "word", meaning: "kelime", caption: "B1 · 1 / 5")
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
            guard let id = slot.wordID else {
                return WordEntry(date: slot.date, word: "Tebrikler", meaning: "Bu seviye tamamlandı")
            }
            guard let word = words.first(where: { $0.id == id }) else { return nil }
            return WordEntry(
                date: slot.date,
                word: word.englishWord,
                meaning: word.turkishMeaning,
                caption: "\(word.cefrLevel.rawValue) · \(slot.index) / \(slot.total)",
                wordID: word.id
            )
        }

        if result.isEmpty {
            return [WordEntry(date: now, word: "Veri yok", meaning: "Uygulamayı aç")]
        }
        return result
    }
}

struct WidgetWordView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry

    private let ink = Color(red: 0.08, green: 0.09, blue: 0.11)

    var body: some View {
        content
            .widgetURL(entry.wordID.flatMap { URL(string: "dailyword://word/\($0)") })
            .containerBackground(for: .widget) { background }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryInline:
            Text("\(entry.word) · \(entry.meaning)")

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Text(entry.word)
                    .font(.caption.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(4)
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.word).font(.headline)
                Text(entry.meaning).font(.subheadline)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .systemSmall:
            home(wordSize: 28, showCaption: false)
                .foregroundStyle(.white)

        case .systemMedium:
            home(wordSize: 38, showCaption: true)

        default:
            home(wordSize: 46, showCaption: true)
                .foregroundStyle(.white)
        }
    }

    private func home(wordSize: CGFloat, showCaption: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if showCaption {
                Text(entry.caption).font(.footnote).opacity(0.7)
            }
            Text(entry.word).font(.system(size: wordSize, weight: .bold))
            Text(entry.meaning).font(.title3)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // Küçük ve büyük koyu, orta açık renk (taslaktaki gibi).
    private var background: Color {
        switch family {
        case .systemSmall, .systemLarge: ink
        default: Color(.systemBackground)
        }
    }
}

struct DailyWordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DailyWordWidget", provider: Provider()) { entry in
            WidgetWordView(entry: entry)
        }
        .configurationDisplayName("Daily Word")
        .description("Günün kelimesi")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryInline, .accessoryCircular, .accessoryRectangular
        ])
    }
}

@main
struct DailyWordWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyWordWidget()
    }
}
