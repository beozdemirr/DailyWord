import SwiftUI

// MARK: - Eşleştirme

struct MatchingGame: View {
    let session: GameSession
    let finish: () -> Void
    @State private var left: [Word] = []
    @State private var right: [Word] = []
    @State private var leftID: Int?
    @State private var rightID: Int?
    @State private var matched: Set<Int> = []
    @State private var isWrong = false     // seçili çift yanlış; sonraki dokunuşta temizlenir

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 6) {
                Text("\(matched.count) / \(left.count) eşleşti").font(.title2.bold())
                Text(isWrong ? "Eşleşmedi, tekrar dene." : "Bir kelimeye, sonra anlamına dokun.")
            }
            .panel(Theme.game, ink: Theme.gameInk)

            // Satır satır dizilir; iki sütunun kutuları aynı boyda kalır.
            ForEach(Array(zip(left, right).enumerated()), id: \.offset) { _, pair in
                HStack(spacing: 12) {
                    GameTile(text: pair.0.englishWord, look: look(pair.0.id, selected: leftID)) {
                        tap(pair.0.id, isLeft: true)
                    }
                    GameTile(text: pair.1.turkishMeaning, look: look(pair.1.id, selected: rightID)) {
                        tap(pair.1.id, isLeft: false)
                    }
                }
            }

            if !left.isEmpty, matched.count == left.count {
                Button("Sonucu gör", action: finish).buttonStyle(.filled)
            }
        }
        .onAppear {
            guard left.isEmpty else { return }
            left = session.words
            right = session.words.shuffled()
        }
        .sensoryFeedback(.success, trigger: matched.count)
        .sensoryFeedback(trigger: isWrong) { _, wrong in wrong ? .error : nil }
    }

    private func look(_ id: Int, selected: Int?) -> GameTile.Look {
        if matched.contains(id) { return .correct }
        guard id == selected else { return .normal }
        return isWrong ? .wrong : .selected
    }

    private func tap(_ id: Int, isLeft: Bool) {
        guard !matched.contains(id) else { return }
        if isWrong {
            leftID = nil
            rightID = nil
            isWrong = false
        }
        if isLeft { leftID = id } else { rightID = id }

        guard let leftID, let rightID, let word = left.first(where: { $0.id == leftID }) else { return }
        // Yanlış, İngilizcesi seçilen kelimeye yazılır.
        session.record(word, isCorrect: leftID == rightID)
        if leftID == rightID {
            matched.insert(leftID)
            self.leftID = nil
            self.rightID = nil
        } else {
            isWrong = true
        }
    }
}
