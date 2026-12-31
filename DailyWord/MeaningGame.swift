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
        .sensoryFeedback(trigger: selectedID) { _, selected in
            guard let selected else { return nil }
            return selected == session.words[index].id ? .success : .error
        }
    }

    @ViewBuilder
    private func question(_ word: Word) -> some View {
        ProgressBar(value: index, total: session.words.count)

        VStack(spacing: 8) {
            BigWord(text: word.englishWord)
            Text("\(word.ipa) · \(word.partOfSpeech)")
        }
        .padding(.vertical, 12)
        .panel(Theme.game, ink: Theme.gameInk)

        ForEach(options) { option in
            GameTile(text: option.turkishMeaning, look: look(option, answer: word)) {
                guard selectedID == nil else { return }
                selectedID = option.id
                session.record(word, isCorrect: option.id == word.id)
            }
        }

        if selectedID != nil {
            Button(index + 1 < session.words.count ? "Devam" : "Sonucu gör", action: next)
                .buttonStyle(.filled)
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
