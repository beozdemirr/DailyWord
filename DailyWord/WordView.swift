import SwiftUI
import AVFoundation

// MARK: - Telaffuz

@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speaker()
    // Synthesizer saklanmazsa ses başlamadan yok olur.
    private let synthesizer = AVSpeechSynthesizer()

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        // Telefon sessizdeyken de duyulsun.
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)

        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in Speaker.shared.releaseAudio() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in Speaker.shared.releaseAudio() }
    }

    // Kısılan müzik, okuma bitince eski sesine dönsün.
    private func releaseAudio() {
        guard !synthesizer.isSpeaking else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Kelime detayı

struct WordView: View {
    @Environment(WordStore.self) private var store
    let word: Word

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Badge(text: "\(word.cefrLevel.rawValue) · \(word.partOfSpeech)")
                    BigWord(text: word.englishWord).padding(.top, 4)
                    Text(word.ipa).foregroundStyle(Theme.brandSoft)
                    Text(word.turkishMeaning)
                        .font(.title2)
                        .multilineTextAlignment(.center)
                }
                .panel(Theme.brand, ink: .white)

                HStack(spacing: 10) {
                    Button { Speaker.shared.speak(word.englishWord) } label: {
                        Label("Dinle", systemImage: "speaker.wave.2.fill")
                    }
                    .buttonStyle(.soft)

                    if !store.isLearned(word) {
                        Button("Öğrendim") { store.learn(word) }
                            .buttonStyle(.filled)
                    } else {
                        Button(store.canUndo(word) ? "Geri al" : "Yeniden göster") { store.showAgain(word) }
                            .buttonStyle(.soft)
                    }
                }

                if let learning = store.learned[word.id] {
                    learningBox(learning)
                }

                Text("Örnek cümleler").font(.title3.bold()).padding(.top, 8)
                example(word.exampleSentence1, word.exampleTranslation1)
                example(word.exampleSentence2, word.exampleTranslation2)
            }
            .padding(20)
        }
        .background(Theme.page)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func learningBox(_ learning: Learning) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(learning.status.rawValue, systemImage: learning.status.icon ?? "circle")
                .font(.headline)
            Text("Öğrenme tarihi: \(dateText(learning.learnedAt))")
            Text("Sonraki tekrar: \(learning.isDue ? "bugün" : dateText(learning.nextReview))")
            if !store.canUndo(word) {
                Text(word.cefrLevel == Planner.level
                     ? "\"Yeniden göster\" dersen kelime yarından itibaren günlük plana döner, tekrar ilerlemesi sıfırlanır."
                     : "\"Yeniden göster\" dersen kelime, \(word.cefrLevel.rawValue) seviyesini seçtiğinde plana girebilir. Tekrar ilerlemesi sıfırlanır.")
                    .padding(.top, 2)
            }
        }
        .font(.footnote)
        .foregroundStyle(learning.status == .forgotten ? Theme.wrongInk : Theme.correctInk)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(learning.status == .forgotten ? Theme.wrong : Theme.correct,
                    in: RoundedRectangle(cornerRadius: 18))
    }

    private func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
    }

    private func example(_ english: String, _ turkish: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(highlighted(english, word: word.englishWord)).font(.title3)
                Text(turkish).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button {
                Speaker.shared.speak(english)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Theme.tint)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Cümleyi dinle")
        }
        .softBox()
    }
}

// Cümlede kelimeyi renklendirir: önce aynısını, sonra ekli hâlini arar (improve → improved, improving).
// Düzensiz çekimler (go → went) renksiz kalır.
func highlighted(_ sentence: String, word: String) -> AttributedString {
    var text = AttributedString(sentence)
    let exact = NSRegularExpression.escapedPattern(for: word)
    var patterns = ["\\b\(exact)\\b"]
    if word.count >= 3 { patterns.append("\\b\(exact)\\p{L}*") }
    if word.count >= 4 {
        patterns.append("\\b\(NSRegularExpression.escapedPattern(for: String(word.dropLast())))\\p{L}*")
    }
    for pattern in patterns {
        if let found = sentence.range(of: pattern, options: [.regularExpression, .caseInsensitive]),
           let range = Range(found, in: text) {
            text[range].foregroundColor = Theme.tint
            text[range].inlinePresentationIntent = .stronglyEmphasized
            break
        }
    }
    return text
}
