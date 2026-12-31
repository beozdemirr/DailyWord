import SwiftUI

// MARK: - Oyun altyapısı
// Yeni oyun eklemek için: GameKind'a bir durum, GameView'daki switch'e oyunun ekranı.

enum GameKind: String, CaseIterable, Identifiable {
    case meaning, matching, crossword

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meaning: "Doğru anlamı bul"
        case .matching: "Eşleştirme"
        case .crossword: "Çengel bulmaca"
        }
    }

    var detail: String {
        switch self {
        case .meaning: "Dört seçenekten doğru Türkçe anlamı seç."
        case .matching: "İngilizce kelimeleri Türkçe anlamlarıyla eşleştir."
        case .crossword: "İpuçları karelerde; birbirini kesen kelimeleri bul."
        }
    }

    var icon: String {
        switch self {
        case .meaning: "checklist"
        case .matching: "arrow.left.arrow.right"
        case .crossword: "squareshape.split.3x3"
        }
    }
}

enum GameSource: String, CaseIterable {
    case learned = "Öğrenilenler", mixed = "Karışık"

    static let minimumLearned = 5
}

enum GameWords {
    private static let count = 5   // bir oyundaki kelime sayısı

    // Oyunun kelimeleri. Anlamı çakışan iki kelime aynı oyuna girmez.
    static func pick(_ source: GameSource, words: [Word], isLearned: (Word) -> Bool) -> [Word] {
        let learned = words.filter(isLearned).shuffled()
        var candidates = learned
        if source == .mixed {
            // En çok yarısı öğrenilenlerden, kalanı seçili seviyenin diğer kelimelerinden.
            let new = words.filter { $0.cefrLevel == Planner.level && !isLearned($0) }.shuffled()
            candidates = Array(learned.prefix(count / 2)) + new + Array(learned.dropFirst(count / 2))
        }

        var picked: [Word] = []
        for word in candidates where picked.count < count {
            if !picked.contains(where: { overlaps($0, word) }) { picked.append(word) }
        }
        return picked.shuffled()
    }

    // Doğru kelime ve üç yanlış seçenek: aynı seviyeden, mümkünse aynı türden.
    static func options(for word: Word, words: [Word]) -> [Word] {
        let sameLevel = words.filter { $0.cefrLevel == word.cefrLevel && $0.id != word.id }.shuffled()
        let ordered = sameLevel.filter { $0.partOfSpeech == word.partOfSpeech }
            + sameLevel.filter { $0.partOfSpeech != word.partOfSpeech }

        var options = [word]
        for candidate in ordered where options.count < 4 {
            if !options.contains(where: { overlaps($0, candidate) }) { options.append(candidate) }
        }
        return options.shuffled()
    }

    // "doğru, kesin" ile "kesin" gibi iki doğru cevap oluşmasını önler.
    private static func overlaps(_ a: Word, _ b: Word) -> Bool {
        a.englishWord == b.englishWord || !meanings(a).isDisjoint(with: meanings(b))
    }

    private static func meanings(_ word: Word) -> Set<String> {
        Set(word.turkishMeaning.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespaces).lowercased(with: Locale(identifier: "tr_TR"))
        })
    }
}

// Oynanan oyunun kelimeleri, puanı ve yanlışları.
@MainActor
@Observable
final class GameSession {
    let words: [Word]
    private(set) var missed: [Word] = []
    private(set) var correctCount = 0
    var isFinished = false

    @ObservationIgnored private var attempted: Set<Int> = []
    @ObservationIgnored private let store: WordStore

    init(words: [Word], store: WordStore) {
        self.words = words
        self.store = store
    }

    // Hepsi doğruysa 100 puan; 5 kelimede her doğru 20 puan.
    var points: Int { words.isEmpty ? 0 : correctCount * 100 / words.count }
    var percent: Int { words.isEmpty ? 0 : Int((Double(correctCount) / Double(words.count) * 100).rounded()) }

    // Her kelimenin yalnızca ilk denemesi sayılır.
    func record(_ word: Word, isCorrect: Bool) {
        guard attempted.insert(word.id).inserted else { return }
        if isCorrect {
            correctCount += 1
        } else {
            missed.append(word)
            store.miss(word)
        }
    }
}

// MARK: - Oyunlar ekranı

struct GamesView: View {
    @Environment(WordStore.self) private var store
    @AppStorage("gameSource") private var savedSource = GameSource.mixed
    @AppStorage("crosswordLanguage") private var language = CrosswordLanguage.english
    @State private var activeGame: GameKind?

    private var hasEnoughLearned: Bool { store.learned.count >= GameSource.minimumLearned }
    private var source: GameSource { hasEnoughLearned ? savedSource : .mixed }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Kelime kaynağı").font(.headline)
                Picker("Kelime kaynağı", selection: hasEnoughLearned ? $savedSource : .constant(.mixed)) {
                    ForEach(GameSource.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(!hasEnoughLearned)

                Text(sourceNote).font(.footnote).foregroundStyle(.secondary)

                ForEach(GameKind.allCases) { kind in
                    if kind == .crossword {
                        crosswordCard
                    } else {
                        Button { activeGame = kind } label: {
                            cardHeader(kind).panel(Theme.game, ink: Theme.gameInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .background(Theme.page)
        .navigationTitle("Oyunlar")
        .fullScreenCover(item: $activeGame) { kind in
            GameView(kind: kind,
                     source: kind == .crossword && !hasEnough(for: language) ? .mixed : source)
        }
    }

    private func cardHeader(_ kind: GameKind) -> some View {
        HStack(spacing: 16) {
            Image(systemName: kind.icon)
                .font(.title.bold())
                .foregroundStyle(Theme.game)
                .frame(width: 64, height: 64)
                .background(Theme.gameInk, in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.title).font(.title3.bold())
                Text(kind.detail).font(.subheadline)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
    }

    // Bulmaca, kartın içindeki iki düğmeden biriyle başlar.
    private var crosswordCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader(.crossword)
            HStack(spacing: 10) {
                ForEach(CrosswordLanguage.allCases, id: \.self) { option in
                    Button(option.rawValue) {
                        language = option
                        activeGame = .crossword
                    }
                    .buttonStyle(FilledButtonStyle(fill: Theme.gameInk, ink: Theme.game))
                }
            }
            if source == .learned, CrosswordLanguage.allCases.contains(where: { !hasEnough(for: $0) }) {
                Text("Öğrenilenlerle bulmaca için uygun en az \(Crossword.minimumLearned) kelime gerekir (İngilizce \(suitableLearned(.english)), Türkçe \(suitableLearned(.turkish))). Yetmezse Karışık açılır.")
                    .font(.footnote)
            }
        }
        .panel(Theme.game, ink: Theme.gameInk)
    }

    // Bulmacaya sığan öğrenilmiş kelime sayısı
    private func suitableLearned(_ language: CrosswordLanguage) -> Int {
        store.words.filter { store.isLearned($0) && language.answer($0) != nil }.count
    }

    private func hasEnough(for language: CrosswordLanguage) -> Bool {
        suitableLearned(language) >= Crossword.minimumLearned
    }

    private var sourceNote: String {
        if !hasEnoughLearned {
            return "Yalnızca öğrenilenlerle oynamak için en az \(GameSource.minimumLearned) öğrenilmiş kelime gerekir (şu an \(store.learned.count)). Şimdilik Karışık ile oynayabilirsin."
        }
        return source == .learned
            ? "Yalnızca öğrendiğin kelimeler sorulur."
            : "Öğrendiğin kelimeler ve \(Planner.level.rawValue) seviyesinin diğer kelimeleri sorulur."
    }
}

// Bütün oyunların ortak çerçevesi: başlatma, kapatma, sonuç.
struct GameView: View {
    @Environment(WordStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let kind: GameKind
    let source: GameSource
    @AppStorage("crosswordLanguage") private var language = CrosswordLanguage.english
    @State private var session: GameSession?
    @State private var puzzle: Crossword?      // yalnızca çengel bulmacada

    var body: some View {
        NavigationStack {
            ScrollView {
                if let session {
                    Group {
                        if session.isFinished {
                            result(session)
                        } else {
                            switch kind {
                            case .meaning: MeaningGame(session: session, finish: finish)
                            case .matching: MatchingGame(session: session, finish: finish)
                            case .crossword:
                                if let puzzle {
                                    CrosswordGame(puzzle: puzzle, session: session, finish: finish)
                                }
                            }
                        }
                    }
                    .id(ObjectIdentifier(session))   // yeni oyunda ekran sıfırlanır
                    .padding(20)
                }
            }
            .background(Theme.page)
            .overlay {
                // Hatasız oyunda kutlama
                if let session, session.isFinished, session.missed.isEmpty, !session.words.isEmpty {
                    ConfettiView().id(ObjectIdentifier(session))
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Word.self) { WordView(word: $0) }
            .toolbar {
                Button("Kapat") { dismiss() }
            }
        }
        .onAppear {
            if session == nil { start() }
        }
    }

    private func start() {
        let words: [Word]
        if kind == .crossword {
            let new = Crossword.make(language, source: source, words: store.words, isLearned: { store.isLearned($0) })
            puzzle = new
            words = new.entries.map(\.word)
        } else {
            words = GameWords.pick(source, words: store.words, isLearned: { store.isLearned($0) })
        }
        session = GameSession(words: words, store: store)
    }

    private func finish() {
        guard let session, !session.isFinished else { return }
        session.isFinished = true
        store.saveGame(kind, source: source, correct: session.correctCount,
                       total: session.words.count, points: session.points)
    }

    private func result(_ session: GameSession) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 10) {
                ScoreRing(points: session.points)
                Text(praise(session.percent)).font(.title2.bold()).padding(.top, 8)
                Text(verbatim: "Başarı %\(session.percent) · \(session.correctCount) / \(session.words.count) doğru")
                    .foregroundStyle(Theme.brandSoft)
            }
            .panel(Theme.brand, ink: .white)

            if !session.missed.isEmpty {
                Text("Yanlış yaptıkların").font(.title3.bold())
                WordList(words: session.missed)
                if session.missed.contains(where: { store.isLearned($0) }) {
                    Text("Bunlardan öğrenmiş oldukların yarın \"Bugün tekrar\"da sorulacak.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            Button("Tekrar oyna", action: start).buttonStyle(.filled)
        }
    }

    private func praise(_ percent: Int) -> String {
        switch percent {
        case 100: "Hatasız, tebrikler!"
        case 60...: "Çok iyi!"
        default: "Tekrar ettikçe oturacak"
        }
    }
}

// Dolarak açılan puan halkası
private struct ScoreRing: View {
    let points: Int       // 0–100
    @State private var progress = 0.0

    var body: some View {
        ZStack {
            Circle().stroke(Theme.brandDeep, lineWidth: 16)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.badge, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(points > 0 ? 1 : 0)
            VStack(spacing: 0) {
                Text("\(points)").font(.system(size: 52, weight: .bold, design: .rounded))
                Text("puan").foregroundStyle(Theme.brandSoft)
            }
        }
        .frame(width: 168, height: 168)
        .padding(8)
        .accessibilityElement(children: .combine)
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) { progress = Double(points) / 100 }
        }
    }
}

// Yukarıdan bir kez dökülen renkli parçalar
private struct ConfettiView: View {
    private struct Piece: Identifiable {
        let id: Int
        let x = CGFloat.random(in: 0...1)
        let delay = Double.random(in: 0...0.7)
        let duration = Double.random(in: 1.6...2.8)
        let spin = Double.random(in: 180...900)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pieces = (0..<50).map { Piece(id: $0) }
    @State private var isFalling = false
    private let colors = [Theme.badge, Theme.review, Theme.game, Theme.tint]

    var body: some View {
        GeometryReader { area in
            if !reduceMotion {
                ForEach(pieces) { piece in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(colors[piece.id % colors.count])
                        .frame(width: 9, height: 15)
                        .rotationEffect(.degrees(isFalling ? piece.spin : 0))
                        .position(x: piece.x * area.size.width,
                                  y: isFalling ? area.size.height + 200 : -200)
                        .animation(.easeIn(duration: piece.duration).delay(piece.delay), value: isFalling)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { isFalling = true }
    }
}

// MARK: - Ortak parçalar

// Seçenek kutusu. Doğru ve yanlış, renkten ayrı olarak simgeyle de belli olur.
struct GameTile: View {
    enum Look { case normal, selected, correct, wrong }

    let text: String
    let look: Look
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(text)
                    .fontWeight(.medium)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if look == .correct {
                    Image(systemName: "checkmark").accessibilityLabel("Doğru")
                } else if look == .wrong {
                    Image(systemName: "xmark").accessibilityLabel("Yanlış")
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(ink)
            .background(fill, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
            .scaleEffect(look == .selected ? 1.03 : look == .wrong ? 0.97 : 1)
            .animation(.snappy(duration: 0.25), value: look)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(look == .selected ? .isSelected : [])
    }

    private var fill: Color {
        switch look {
        case .normal: Theme.row
        case .selected: Theme.brand
        case .correct: Theme.correct
        case .wrong: Theme.wrong
        }
    }

    private var ink: Color {
        switch look {
        case .normal: Theme.ink
        case .selected: .white
        case .correct: Theme.correctInk
        case .wrong: Theme.wrongInk
        }
    }
}
