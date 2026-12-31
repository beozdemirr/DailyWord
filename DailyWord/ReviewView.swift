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
        VStack(spacing: 20) {
            if let queue {
                if index < queue.count {
                    ProgressBar(value: index, total: queue.count)
                    FlipCard(word: queue[index], revealed: revealed) { revealed.toggle() }
                        .id(index)   // yeni kart her zaman ön yüzüyle gelir
                        .transition(.opacity)
                    buttons(queue[index])
                } else {
                    summary(total: queue.count)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.page)
        .navigationTitle("Bugün tekrar")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: revealed)
        .onAppear {
            if queue == nil { queue = store.dueWords }
        }
    }

    @ViewBuilder
    private func buttons(_ word: Word) -> some View {
        if revealed {
            HStack(spacing: 12) {
                Button("Bilemedim") { answer(word, isCorrect: false) }
                    .buttonStyle(.soft)
                Button("Bildim") { answer(word, isCorrect: true) }
                    .buttonStyle(.filled)
            }
        } else {
            Button("Cevabı göster") { revealed = true }
                .buttonStyle(.filled)
        }
    }

    private func summary(total: Int) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 52))
            Text("Tekrar bitti").font(.title.bold())
            Text("Tekrar edilen: \(total) · Bilinen: \(correctCount)")
            if correctCount < total {
                Text("Bilemediğin kelimeler yarın yeniden sorulacak.")
                    .multilineTextAlignment(.center)
            }
            Button("Bugüne dön") { dismiss() }
                .buttonStyle(.filled)
                .padding(.top, 8)
        }
        .panel(Theme.review, ink: Theme.reviewInk)
    }

    private func answer(_ word: Word, isCorrect: Bool) {
        // Cevap kaydedilemediyse aynı kelimede kal.
        guard store.answer(word, isCorrect: isCorrect) else { return }
        if isCorrect { correctCount += 1 }
        withAnimation(.easeInOut(duration: 0.25)) {
            revealed = false
            index += 1
        }
    }
}

// Ön yüzde İngilizcesi, arka yüzde anlamı olan kart.
private struct FlipCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let word: Word
    let revealed: Bool
    let flip: () -> Void

    var body: some View {
        ZStack {
            side {
                BigWord(text: word.englishWord)
                Text("\(word.ipa) · \(word.partOfSpeech)")
                Button { Speaker.shared.speak(word.englishWord) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.title2)
                        .frame(width: 56, height: 56)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Telaffuzu dinle")
                Label("Çevirmek için dokun", systemImage: "arrow.triangle.2.circlepath")
                    .font(.footnote)
            }
            .modifier(FlipSide(angle: revealed ? 180 : 0, rotates: !reduceMotion))
            .accessibilityHidden(revealed)

            side {
                Text(word.turkishMeaning)
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .minimumScaleFactor(0.6)
                Text(word.exampleSentence1).font(.title3).padding(.top, 12)
                Text(word.exampleTranslation1).font(.subheadline)
            }
            .modifier(FlipSide(angle: revealed ? 0 : -180, rotates: !reduceMotion))
            .accessibilityHidden(!revealed)
        }
        .animation(.easeInOut(duration: 0.45), value: revealed)
        .contentShape(Rectangle())
        .onTapGesture(perform: flip)
    }

    private func side<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 10, content: content)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.reviewInk)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.review, in: RoundedRectangle(cornerRadius: 28))
    }
}

// Kartın bir yüzü: yalnızca kullanıcıya dönükken görünür.
private struct FlipSide: ViewModifier, Animatable {
    var angle: Double
    let rotates: Bool     // "Hareketi Azalt" açıksa dönmeden değişir

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(rotates ? angle : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .opacity(abs(angle) < 90 ? 1 : 0)
            .allowsHitTesting(abs(angle) < 90)
    }
}

// Tekrar ve oyunlarda kaçıncı kelimede olunduğu
struct ProgressBar: View {
    let value: Int
    let total: Int

    var body: some View {
        HStack(spacing: 12) {
            ProgressView(value: Double(value), total: Double(max(total, 1)))
                .scaleEffect(y: 2)
                .animation(.easeInOut, value: value)
            Text("\(min(value + 1, total)) / \(total)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}
