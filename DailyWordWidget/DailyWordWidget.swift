import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let word: String
    let meaning: String
    var level = ""            // "B1"
    var position = ""         // "2 / 5"
    var detail = ""           // "/ɪmˈpruːv/ · fiil"
    var example = ""
    var translation = ""
    var wordID: Int? = nil
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, word: "word", meaning: "kelime", level: "B1", position: "1 / 5", detail: "/wɜːrd/ · isim")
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
                level: word.cefrLevel.rawValue,
                position: "\(slot.index) / \(slot.total)",
                detail: "\(word.ipa) · \(word.partOfSpeech)",
                example: word.exampleSentence1,
                translation: word.exampleTranslation1,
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
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: WordEntry

    var body: some View {
        content
            .widgetURL(entry.wordID.flatMap { URL(string: "dailyword://word/\($0)") })
            .containerBackground(for: .widget) { Theme.brand }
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
            VStack(alignment: .leading, spacing: 4) {
                header
                Spacer(minLength: 0)
                word(size: 28)
                Text(entry.meaning).font(.subheadline).foregroundStyle(Theme.brandSoft)
                    .lineLimit(2)
            }
            .home()

        case .systemMedium:
            VStack(alignment: .leading, spacing: 4) {
                header
                Spacer(minLength: 0)
                word(size: 36)
                detail
                Text(entry.meaning).font(.title3).lineLimit(1)
            }
            .home()

        default:
            VStack(alignment: .leading, spacing: 8) {
                header
                Spacer(minLength: 0)
                word(size: 46)
                detail
                Text(entry.meaning).font(.title2).lineLimit(1)
                Spacer(minLength: 0)
                if !entry.example.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.example).font(.headline)
                        Text(entry.translation).font(.subheadline).foregroundStyle(Theme.brandSoft)
                    }
                    .lineLimit(3)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(box, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .home()
        }
    }

    // Seviye etiketi ve günün kaçıncı kelimesi olduğu
    @ViewBuilder
    private var header: some View {
        if !entry.level.isEmpty {
            HStack {
                if renderingMode == .fullColor {
                    Badge(text: entry.level)
                } else {
                    // Renkli veya saydam ana ekranda dolgulu etiketin yazısı kaybolur.
                    Text(entry.level).font(.subheadline.bold())
                }
                Spacer()
                Text(entry.position)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.brandSoft)
            }
        }
    }

    private func word(size: CGFloat) -> some View {
        Text(entry.word)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    @ViewBuilder
    private var detail: some View {
        if !entry.detail.isEmpty {
            Text(entry.detail).font(.footnote).foregroundStyle(Theme.brandSoft).lineLimit(1)
        }
    }

    private var box: Color {
        renderingMode == .fullColor ? Theme.brandDeep : .white.opacity(0.12)
    }
}

private extension View {
    // Ana ekran boyutlarının ortak yerleşimi
    func home() -> some View {
        foregroundStyle(.white)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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
