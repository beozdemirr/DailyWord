import SwiftUI

enum AppTab: Hashable {
    case today, games, archive, stats
}

// Sekmeler, ayarlar, ilk seviye testi ve widget bağlantısı.
struct ContentView: View {
    @Environment(WordStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("placementDone") private var placementDone = false
    @AppStorage("theme") private var theme = "system"
    @State private var tab = AppTab.today
    @State private var showSettings = false
    @State private var showTest = false
    @State private var activeGame: GameKind?
    @State private var linkedWord: Word?      // widget'tan açılan kelime

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                TodayView(tab: $tab, showSettings: $showSettings)
                    // Değere bağlı geçiş: kelime plandan çıkınca açık detay ekranı değişmez.
                    .navigationDestination(for: Word.self) { WordView(word: $0) }
                    .navigationDestination(item: $linkedWord) { WordView(word: $0) }
            }
            .tabItem { Label("Bugün", systemImage: "sun.max.fill") }
            .tag(AppTab.today)

            NavigationStack { GamesView(activeGame: $activeGame) }
                .tabItem { Label("Oyunlar", systemImage: "gamecontroller.fill") }
                .tag(AppTab.games)

            NavigationStack {
                ArchiveView()
                    .navigationDestination(for: Word.self) { WordView(word: $0) }
            }
            .tabItem { Label("Arşiv", systemImage: "books.vertical.fill") }
            .tag(AppTab.archive)

            NavigationStack { StatsView() }
                .tabItem { Label("İstatistik", systemImage: "chart.bar.fill") }
                .tag(AppTab.stats)
        }
        .onOpenURL { url in
            // dailyword://word/42
            guard url.host() == "word", let id = Int(url.lastPathComponent) else { return }
            showSettings = false
            activeGame = nil      // açık oyun kelimenin üstünü kapatmasın
            tab = .today
            linkedWord = store.word(id)
        }
        .onAppear {
            store.refresh()
            if !placementDone { showTest = true }
        }
        .sheet(isPresented: $showSettings, onDismiss: store.refresh) { SettingsView() }
        .fullScreenCover(isPresented: $showTest, onDismiss: store.refresh) { PlacementTestView() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refresh() }
        }
        // Yeni kelime öğrenilince hafif titreşim; geri almada yok.
        .sensoryFeedback(trigger: store.learned.count) { old, new in new > old ? .success : nil }
        .tint(Theme.tint)
        .preferredColorScheme(theme == "light" ? .light : theme == "dark" ? .dark : nil)
    }
}

// MARK: - Bugün

// Bugün ekranından açılan listeler.
private enum Screen: Hashable {
    case tomorrow, review
}

struct TodayView: View {
    @Environment(WordStore.self) private var store
    @Binding var tab: AppTab
    @Binding var showSettings: Bool

    var body: some View {
        let today = store.words(forDayOffset: 0)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(Date.now.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(Locale(identifier: "tr_TR"))))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if store.stats.streak > 0 { streakButton }
                    Badge(text: Planner.level.rawValue)
                }

                hero
                tiles

                if !today.isEmpty {
                    Text("Günün kelimeleri").font(.title3.bold()).padding(.top, 8)
                    WordList(words: today)
                }

                NavigationLink(value: Screen.tomorrow) {
                    HStack {
                        Text("Yarının kelimeleri").fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.bold())
                    }
                    .foregroundStyle(Theme.tint)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(Theme.page)
        .navigationTitle("Bugün")
        .navigationDestination(for: Screen.self) { screen in
            switch screen {
            case .tomorrow: TomorrowView()
            case .review: ReviewView()
            }
        }
        .toolbar {
            Button { showSettings = true } label: { Image(systemName: "gearshape.fill") }
                .accessibilityLabel("Ayarlar")
        }
    }

    // Bugün henüz bir şey yapılmadıysa alev soluk görünür.
    private var streakButton: some View {
        Button { tab = .stats } label: {
            Label("\(store.stats.streak) gün", systemImage: "flame.fill")
                .labelStyle(.titleAndIcon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(store.stats.isActiveToday ? Theme.gameBar : .secondary)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(store.stats.streak) günlük seri, istatistikleri aç")
    }

    @ViewBuilder
    private var hero: some View {
        let slot = Planner.currentSlot(in: store.plans)
        if let slot, let word = slot.wordID.flatMap({ store.word($0) }) {
            VStack(spacing: 18) {
                NavigationLink(value: word) {
                    VStack(spacing: 8) {
                        Text("\(slot.index) / \(slot.total)")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Theme.brandDeep, in: Capsule())
                            .accessibilityLabel("Günün \(slot.index). kelimesi, toplam \(slot.total)")
                        VStack(spacing: 8) {
                            BigWord(text: word.englishWord)
                            Text("\(word.ipa) · \(word.partOfSpeech)").foregroundStyle(Theme.brandSoft)
                            Text(word.turkishMeaning).font(.title2)
                        }
                        .id(word.id)
                        .transition(.opacity)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                HStack(spacing: 10) {
                    Button { Speaker.shared.speak(word.englishWord) } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .buttonStyle(FilledButtonStyle(fill: Theme.brandDeep, ink: .white))
                    .frame(width: 60)
                    .accessibilityLabel("Telaffuzu dinle")

                    if store.isLearned(word) {
                        // Yerine gelecek kelime kalmadıysa öğrenilen kelime burada durur.
                        Button("Öğrenildi · Geri al") { store.showAgain(word) }
                            .buttonStyle(.onBrand)
                    } else {
                        Button("Öğrendim") { store.learn(word) }
                            .buttonStyle(.onBrand)
                    }
                }
            }
            .panel(Theme.brand, ink: .white)
            .animation(.easeInOut(duration: 0.35), value: word.id)
        } else if slot != nil {
            levelDone
        }

        // Kelime değiştiyse son öğrenileni geri alma satırı.
        if let last = store.lastLearned, last.id != slot?.wordID, store.canUndo(last) {
            HStack {
                Label("\(last.englishWord) öğrenildi", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Geri al") { store.showAgain(last) }
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
            }
        }
    }

    private var tiles: some View {
        let due = store.dueWords.count
        return HStack(spacing: 12) {
            NavigationLink(value: Screen.review) {
                tile("Tekrar", due > 0 ? "\(due) kelime" : "Bekleyen yok",
                     icon: "arrow.triangle.2.circlepath", fill: Theme.review, ink: Theme.reviewInk)
            }
            .disabled(due == 0)

            Button { tab = .games } label: {
                tile("Oyna", "\(GameKind.allCases.count) oyun",
                     icon: "gamecontroller.fill", fill: Theme.game, ink: Theme.gameInk)
            }
        }
        .buttonStyle(.plain)
    }

    private func tile(_ title: String, _ detail: String, icon: String, fill: Color, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: icon).font(.title2).padding(.bottom, 6)
            Text(title).font(.headline)
            Text(detail).font(.subheadline)
        }
        .foregroundStyle(ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 22))
    }

    private var levelDone: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy.fill").font(.largeTitle).foregroundStyle(Theme.badge)
            Text("Bu seviye tamamlandı").font(.title2.bold())
            Text("\(Planner.level.rawValue) kelimelerinin hepsini öğrendin. Başka bir seviye seçebilir veya arşivden kelimeleri yeniden gösterebilirsin.")
                .foregroundStyle(Theme.brandSoft)
                .multilineTextAlignment(.center)
            Button("Seviye seç") { showSettings = true }
                .buttonStyle(.onBrand)
        }
        .panel(Theme.brand, ink: .white)
    }
}

// MARK: - Yarın

struct TomorrowView: View {
    @Environment(WordStore.self) private var store

    var body: some View {
        let words = store.words(forDayOffset: 1)
        ScrollView {
            if words.isEmpty {
                Text("Yarın için öğrenilecek kelime kalmadı.")
                    .foregroundStyle(.secondary)
                    .padding(20)
            } else {
                WordList(words: words).padding(20)
            }
        }
        .background(Theme.page)
        .navigationTitle("Yarın")
    }
}
