import SwiftUI

// MARK: - Bugün tekrar

struct ReviewView: View {
    @Environment(WordStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var queue: [Word]?       // ekran açılınca bir kez alınır
    @State private var index = 0
    @State private var revealed = false
    @State private var correctCount = 0

    var body: some View {
        ScrollView {
            if let queue {
                if index < queue.count {
                    card(queue[index], total: queue.count)
                } else {
                    summary(total: queue.count)
                }
            }
        }
        .background(pageColor)
        .safeAreaInset(edge: .bottom) {
            if let queue, index < queue.count {
                buttons(queue[index])
                    .padding(20)
                    .background(pageColor)
            }
        }
        .navigationTitle("Bugün tekrar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if queue == nil { queue = store.dueWords }
        }
    }

    private func card(_ word: Word, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("\(index + 1) / \(total)")
                .font(.footnote).foregroundStyle(.secondary)
            ProgressView(value: Double(index), total: Double(total))

            VStack(alignment: .leading, spacing: 8) {
                Text(word.englishWord)
                    .font(.system(size: 46, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(word.ipa) · \(word.partOfSpeech)").foregroundStyle(.secondary)
            }

            Button {
                Speaker.shared.speak(word.englishWord)
            } label: {
                Label("Telaffuzu dinle", systemImage: "speaker.wave.2.fill")
                    .frame(minHeight: 44)
            }

            if revealed {
                VStack(alignment: .leading, spacing: 12) {
                    Text(word.turkishMeaning).font(.title)
                    Text(word.exampleSentence1).font(.title3)
                    Text(word.exampleTranslation1)
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .card()
            } else {
                Text("Anlamını hatırlıyor musun?").foregroundStyle(.secondary)
            }
        }
        .padding(20)
    }

    @ViewBuilder
    private func buttons(_ word: Word) -> some View {
        if revealed {
            HStack(spacing: 12) {
                Button { answer(word, isCorrect: false) } label: { buttonText("Bilemedim") }
                    .buttonStyle(.bordered)
                Button { answer(word, isCorrect: true) } label: { buttonText("Bildim") }
                    .buttonStyle(.borderedProminent)
            }
        } else {
            Button { revealed = true } label: { buttonText("Cevabı göster") }
                .buttonStyle(.borderedProminent)
        }
    }

    private func buttonText(_ title: String) -> some View {
        Text(title)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func summary(total: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tekrar bitti").font(.title2.bold())
            Text("Tekrar edilen: \(total) · Bilinen: \(correctCount)")
            if correctCount < total {
                Text("Bilemediğin kelimeler yarın yeniden sorulacak.")
                    .foregroundStyle(.secondary)
            }
            Button { dismiss() } label: { buttonText("Bugüne dön") }
                .buttonStyle(.borderedProminent)
        }
        .card()
        .padding(20)
    }

    private func answer(_ word: Word, isCorrect: Bool) {
        // Cevap kaydedilemediyse aynı kelimede kal.
        guard store.answer(word, isCorrect: isCorrect) else { return }
        if isCorrect { correctCount += 1 }
        revealed = false
        index += 1
    }
}
