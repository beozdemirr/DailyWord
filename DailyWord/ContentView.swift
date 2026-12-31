import SwiftUI
import WidgetKit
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

private let accent = Color(red: 0.20, green: 0.22, blue: 0.79)
private let ink = Color(red: 0.08, green: 0.09, blue: 0.11)
private let pageColor = Color(.systemGroupedBackground)
private let cardColor = Color(.secondarySystemGroupedBackground)

private extension View {
    func card() -> some View {
        padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor, in: RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Bugün

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var plans: [DayPlan] = []
    @State private var showSettings = false
    @AppStorage("placementDone") private var placementDone = false
    @AppStorage("theme") private var theme = "system"
    @State private var showTest = false
    @State private var linkedWord: Word?      // widget'tan açılan kelime
    private let words = WordRepository.load()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("\(Date.now.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(Locale(identifier: "tr_TR")))) · \(Planner.level.rawValue)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    hero

                    Text("Günün kelimeleri").font(.headline)
                    wordList(words(forDayOffset: 0))

                    NavigationLink("Yarının kelimeleri") {
                        listScreen("Yarın", words(forDayOffset: 1))
                    }
                    .frame(minHeight: 44)

                    NavigationLink("Tüm kelimeler (\(words.count))") {
                        listScreen("Tüm kelimeler", words)
                    }
                    .frame(minHeight: 44)
                }
                .padding(20)
            }
            .background(pageColor)
            .navigationTitle("Bugün")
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
            linkedWord = word(id)
        }
        .preferredColorScheme(theme == "light" ? .light : theme == "dark" ? .dark : nil)
        .onAppear {
            refresh()
            if !placementDone { showTest = true }
        }
        .sheet(isPresented: $showSettings, onDismiss: refresh) { SettingsView() }
        .fullScreenCover(isPresented: $showTest, onDismiss: refresh) { PlacementTestView() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
    }

    @ViewBuilder
    private var hero: some View {
        if let slot = Planner.currentSlot(in: plans), let word = word(slot.wordID) {
            NavigationLink {
                WordView(word: word)
            } label: {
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
        }
    }

    private func wordList(_ list: [Word]) -> some View {
        // Lazy: satırlar ekrana gelince kurulur, uzun listede akıcı kalır.
        LazyVStack(spacing: 0) {
            ForEach(list) { word in
                NavigationLink {
                    WordView(word: word)
                } label: {
                    HStack {
                        Text(word.englishWord).fontWeight(.semibold)
                        Spacer()
                        Text(word.turkishMeaning).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if word.id != list.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 18)
        .background(cardColor, in: RoundedRectangle(cornerRadius: 20))
    }

    private func listScreen(_ title: String, _ list: [Word]) -> some View {
        ScrollView {
            wordList(list).padding(20)
        }
        .background(pageColor)
        .navigationTitle(title)
    }

    private func words(forDayOffset offset: Int) -> [Word] {
        let day = Calendar.current.date(byAdding: .day, value: offset, to: Planner.wordDay(for: .now))!
        let ids = plans.first { $0.day == day }?.wordIDs ?? []
        return ids.compactMap { word($0) }
    }

    private func word(_ id: Int) -> Word? {
        words.first { $0.id == id }
    }

    private func refresh() {
        plans = Planner.refresh(words: words)
        WidgetCenter.shared.reloadAllTimelines()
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
