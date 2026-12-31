import SwiftUI

// MARK: - Oyun altyapısı
// Yeni oyun eklemek için: GameKind'a bir durum, GameView'daki switch'e oyunun ekranı.

enum GameKind: String, CaseIterable, Identifiable {
    case meaning, matching

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meaning: "Doğru anlamı bul"
        case .matching: "Eşleştirme"
        }
    }

    var detail: String {
        switch self {
        case .meaning: "Dört seçenekten doğru Türkçe anlamı seç."
        case .matching: "İngilizce kelimeleri Türkçe anlamlarıyla eşleştir."
        }
    }

    var icon: String {
        switch self {
        case .meaning: "checklist"
        case .matching: "arrow.left.arrow.right"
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
                    Button { activeGame = kind } label: {
                        HStack(spacing: 16) {
                            Image(systemName: kind.icon).font(.title2).frame(width: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(kind.title).font(.headline)
                                Text(kind.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .card()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(pageColor)
        .navigationTitle("Oyunlar")
        .fullScreenCover(item: $activeGame) { GameView(kind: $0, source: source) }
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
    @State private var session: GameSession?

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
                            }
                        }
                    }
                    .id(ObjectIdentifier(session))   // yeni oyunda ekran sıfırlanır
                    .padding(20)
                }
            }
            .background(pageColor)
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
        let words = GameWords.pick(source, words: store.words, isLearned: { store.isLearned($0) })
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
            VStack(alignment: .leading, spacing: 8) {
                Text("Oyun bitti").font(.headline)
                Text("\(session.points) puan").font(.system(size: 46, weight: .bold))
                Text(verbatim: "Başarı %\(session.percent) · \(session.correctCount) / \(session.words.count) doğru")
                    .foregroundStyle(.secondary)
            }
            .card()

            if session.missed.isEmpty {
                Text("Hiç yanlışın yok, tebrikler!")
            } else {
                Text("Yanlış yaptıkların").font(.headline)
                WordList(words: session.missed)
                if session.missed.contains(where: { store.isLearned($0) }) {
                    Text("Bunlardan öğrenmiş oldukların yarın \"Bugün tekrar\"da sorulacak.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            GameButton(title: "Tekrar oyna", action: start)
        }
    }
}

// MARK: - Ortak parçalar

struct GameButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
    }
}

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
            .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
            .background(cardColor, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(color, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(look == .selected ? .isSelected : [])
    }

    private var color: Color {
        switch look {
        case .normal: .clear
        case .selected: accent
        case .correct: .green
        case .wrong: .red
        }
    }
}
