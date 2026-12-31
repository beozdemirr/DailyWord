import SwiftUI
import AVFoundation

// MARK: - Telaffuz

@MainActor
final class Speaker {
    static let shared = Speaker()
    // Synthesizer saklanmazsa ses başlamadan yok olur.
    private let synthesizer = AVSpeechSynthesizer()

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
}

// MARK: - Stil

let accent = Color(red: 0.20, green: 0.22, blue: 0.79)
private let ink = Color(red: 0.08, green: 0.09, blue: 0.11)
let pageColor = Color(.systemGroupedBackground)
let cardColor = Color(.secondarySystemGroupedBackground)

extension View {
    func card() -> some View {
        padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor, in: RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Bugün

// Bugün ekranından açılan listeler.
private enum Screen: Hashable {
    case tomorrow, archive, review, games
}

struct ContentView: View {
    @Environment(WordStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @AppStorage("placementDone") private var placementDone = false
    @AppStorage("theme") private var theme = "system"
    @State private var showTest = false
    @State private var linkedWord: Word?      // widget'tan açılan kelime

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("\(Date.now.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(Locale(identifier: "tr_TR")))) · \(Planner.level.rawValue)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    hero

                    reviewRow

                    if !words(forDayOffset: 0).isEmpty {
                        Text("Günün kelimeleri").font(.headline)
                        WordList(words: words(forDayOffset: 0))
                    }

                    NavigationLink("Oyunlar", value: Screen.games)
                        .frame(minHeight: 44)
                    NavigationLink("Yarının kelimeleri", value: Screen.tomorrow)
                        .frame(minHeight: 44)
                    NavigationLink("Kelime arşivi", value: Screen.archive)
                        .frame(minHeight: 44)
                }
                .padding(20)
            }
            .background(pageColor)
            .navigationTitle("Bugün")
            // Değere bağlı geçiş: kelime plandan çıkınca açık detay ekranı değişmez.
            .navigationDestination(for: Word.self) { WordView(word: $0) }
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .tomorrow: tomorrowScreen
                case .archive: ArchiveView()
                case .review: ReviewView()
                case .games: GamesView()
                }
            }
            .navigationDestination(item: $linkedWord) { WordView(word: $0) }
            .toolbar {
                Button("Ayarlar") { showSettings = true }
            }
        }
        .tint(accent)
        .onOpenURL { url in
            // dailyword://word/42
            guard url.host() == "word", let id = Int(url.lastPathComponent) else { return }
            showSettings = false
            linkedWord = store.word(id)
        }
        .preferredColorScheme(theme == "light" ? .light : theme == "dark" ? .dark : nil)
        .onAppear {
            store.refresh()
            if !placementDone { showTest = true }
        }
        .sheet(isPresented: $showSettings, onDismiss: store.refresh) { SettingsView() }
        .fullScreenCover(isPresented: $showTest, onDismiss: store.refresh) { PlacementTestView() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refresh() }
        }
    }

    @ViewBuilder
    private var hero: some View {
        let slot = Planner.currentSlot(in: store.plans)
        if let slot, let word = slot.wordID.flatMap({ store.word($0) }) {
            NavigationLink(value: word) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Şu anki kelime · \(slot.index) / \(slot.total)")
                        .font(.footnote).opacity(0.7)
                    Text(word.englishWord)
                        .font(.system(size: 44, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("\(word.ipa) · \(word.partOfSpeech)").opacity(0.7)
                    Text(word.turkishMeaning).font(.title2)
                    Text("Örnek cümleler için dokun")
                        .font(.footnote).opacity(0.7).padding(.top, 8)
                }
                .foregroundStyle(.white)
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ink, in: RoundedRectangle(cornerRadius: 28))
            }
            .buttonStyle(.plain)

            LearnButton(word: word)
        } else if slot != nil {
            levelDone
        }

        // Kelime değiştiyse son öğrenileni geri alma satırı.
        if let last = store.lastLearned, last.id != slot?.wordID, store.canUndo(last) {
            HStack {
                Text("\(last.englishWord) öğrenildi").foregroundStyle(.secondary)
                Spacer()
                Button("Geri al") { store.showAgain(last) }
                    .frame(minHeight: 44)
            }
        }
    }

    @ViewBuilder
    private var reviewRow: some View {
        let count = store.dueWords.count
        if count > 0 {
            NavigationLink(value: Screen.review) {
                HStack {
                    Label("Bugün tekrar", systemImage: "arrow.triangle.2.circlepath")
                        .fontWeight(.semibold)
                    Spacer()
                    Text("\(count) kelime").foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .card()
            }
            .buttonStyle(.plain)
        }
    }

    private var levelDone: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Bu seviye tamamlandı").font(.title2.bold())
            Text("\(Planner.level.rawValue) kelimelerinin hepsini öğrendin. Ayarlar'dan başka bir seviye seçebilir veya arşivden kelimeleri yeniden gösterebilirsin.")
                .foregroundStyle(.secondary)
            Button("Seviye seç") { showSettings = true }
                .buttonStyle(.borderedProminent)
        }
        .card()
    }

    private var tomorrowScreen: some View {
        ScrollView {
            if words(forDayOffset: 1).isEmpty {
                Text("Yarın için öğrenilecek kelime kalmadı.")
                    .foregroundStyle(.secondary)
                    .padding(20)
            } else {
                WordList(words: words(forDayOffset: 1)).padding(20)
            }
        }
        .background(pageColor)
        .navigationTitle("Yarın")
    }

    private func words(forDayOffset offset: Int) -> [Word] {
        let day = Calendar.current.date(byAdding: .day, value: offset, to: Planner.wordDay(for: .now))!
        let ids = store.plans.first { $0.day == day }?.wordIDs ?? []
        return ids.compactMap { store.word($0) }
    }
}

// MARK: - Kelime detayı

struct WordView: View {
    let word: Word

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(word.cefrLevel.rawValue) · \(word.partOfSpeech)")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(word.englishWord)
                        .font(.system(size: 46, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(word.ipa).foregroundStyle(.secondary)
                    Text(word.turkishMeaning).font(.title)
                }

                Button {
                    Speaker.shared.speak(word.englishWord)
                } label: {
                    Label("Telaffuzu dinle", systemImage: "speaker.wave.2.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                LearnButton(word: word)

                Text("Örnek cümleler").font(.headline)
                example(word.exampleSentence1, word.exampleTranslation1)
                example(word.exampleSentence2, word.exampleTranslation2)
            }
            .padding(20)
        }
        .background(pageColor)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func example(_ english: String, _ turkish: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(english).font(.title3)
                Text(turkish).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button {
                Speaker.shared.speak(english)
            } label: {
                Image(systemName: "speaker.wave.2")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Cümleyi dinle")
        }
        .card()
    }
}

// MARK: - Öğrendim düğmesi

struct LearnButton: View {
    @Environment(WordStore.self) private var store
    let word: Word

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let learning = store.learned[word.id] {
                VStack(alignment: .leading, spacing: 4) {
                    Label(learning.status.rawValue, systemImage: learning.status.icon ?? "circle")
                    Text("Öğrenme tarihi: \(dateText(learning.learnedAt))")
                    Text("Sonraki tekrar: \(learning.isDue ? "bugün" : dateText(learning.nextReview))")
                }
                .font(.footnote).foregroundStyle(.secondary)
                if store.canUndo(word) {
                    button("Geri al", "arrow.uturn.backward") { store.showAgain(word) }
                } else {
                    button("Yeniden göster", "arrow.clockwise") { store.showAgain(word) }
                    Text(word.cefrLevel == Planner.level
                         ? "Kelime yarından itibaren günlük plana döner, tekrar ilerlemesi sıfırlanır."
                         : "Kelime, \(word.cefrLevel.rawValue) seviyesini seçtiğinde plana girebilir. Tekrar ilerlemesi sıfırlanır.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                button("Öğrendim", "checkmark") { store.learn(word) }
            }
        }
    }

    private func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
    }

    private func button(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
    }
}
