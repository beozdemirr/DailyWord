import SwiftUI

// MARK: - Doğru anlamı bul

struct MeaningGame: View {
    @Environment(WordStore.self) private var store
    let session: GameSession
    let finish: () -> Void
    @State private var index = 0
    @State private var options: [Word] = []
    @State private var selectedID: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if session.words.indices.contains(index) {
                question(session.words[index])
            }
        }
        .onAppear {
            if options.isEmpty { loadOptions() }
        }
    }

    @ViewBuilder
    private func question(_ word: Word) -> some View {
        HStack {
            Text("Soru \(index + 1) / \(session.words.count)")
            Spacer()
            Text("\(session.points) puan")
        }
        .font(.footnote).foregroundStyle(.secondary)
        ProgressView(value: Double(index), total: Double(session.words.count))

        Text(word.englishWord)
            .font(.system(size: 42, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.top, 12)
        Text("\(word.ipa) · \(word.partOfSpeech)").foregroundStyle(.secondary)

        ForEach(options) { option in
            GameTile(text: option.turkishMeaning, look: look(option, answer: word)) {
                guard selectedID == nil else { return }
                selectedID = option.id
                session.record(word, isCorrect: option.id == word.id)
            }
        }

        if selectedID != nil {
            GameButton(title: index + 1 < session.words.count ? "Devam" : "Sonucu gör", action: next)
        }
    }

    // Cevaptan sonra doğru seçenek her zaman gösterilir.
    private func look(_ option: Word, answer: Word) -> GameTile.Look {
        guard let selectedID else { return .normal }
        if option.id == answer.id { return .correct }
        return option.id == selectedID ? .wrong : .normal
    }

    private func next() {
        guard index + 1 < session.words.count else {
            finish()
            return
        }
        index += 1
        selectedID = nil
        loadOptions()
    }

    private func loadOptions() {
        guard session.words.indices.contains(index) else { return }
        options = GameWords.options(for: session.words[index], words: store.words)
    }
}
