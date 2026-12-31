import Foundation

// MARK: - Çengel bulmaca üretici

enum CrosswordLanguage: String, CaseIterable {
    case english = "İngilizce bul", turkish = "Türkçe bul"

    // Ekrandaki harf tuşları
    var keyRows: [[Character]] {
        switch self {
        case .english: ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"].map { Array($0) }
        case .turkish: ["ERTYUIOPĞÜ", "ASDFGHJKLŞİ", "ZCVBNMÖÇ"].map { Array($0) }
        }
    }

    func clue(_ word: Word) -> String {
        self == .english ? word.turkishMeaning : word.englishWord
    }

    // Bulmacaya yazılacak cevap; uygun değilse nil. Yalnızca tek kelimelik, 3–8 harfli cevaplar.
    func answer(_ word: Word) -> [Character]? {
        let text = self == .english ? word.englishWord : word.turkishMeaning
        // Türkçede i → İ, ı → I olmalı; şapkalı harflerin tuşu yok.
        let locale = Locale(identifier: self == .english ? "en_US" : "tr_TR")
        let upper = text.uppercased(with: locale)
            .replacingOccurrences(of: "Â", with: "A")
            .replacingOccurrences(of: "Î", with: "İ")
            .replacingOccurrences(of: "Û", with: "U")
        let answer = Array(upper)
        let keys = Set(keyRows.joined())
        guard (3...8).contains(answer.count), answer.allSatisfy({ keys.contains($0) }) else { return nil }
        // "park" → "park" gibi cevabı söyleyen ipuçları olmasın.
        return clue(word).uppercased(with: locale) == upper ? nil : answer
    }
}

struct GridCell: Hashable {
    let row: Int
    let column: Int
}

struct CrosswordEntry {
    let word: Word
    let clue: String
    let answer: [Character]
    let clueCell: GridCell      // ilk harfin hemen solunda veya üstünde
    let isAcross: Bool

    var cells: [GridCell] {
        (1...answer.count).map { step in
            GridCell(row: clueCell.row + (isAcross ? 0 : step),
                     column: clueCell.column + (isAcross ? step : 0))
        }
    }
}

struct Crossword {
    let entries: [CrosswordEntry]
    let language: CrosswordLanguage
    let rows: Int
    let columns: Int

    static let minimumLearned = 10          // "Öğrenilenler" için uygun kelime sayısı
    private static let maxRows = 9
    private static let maxColumns = 8
    private static let targetCount = 7
    private static let mixedPool = 40       // Karışık'ta bundan azsa alt seviyelerden tamamlanır

    static func make(_ language: CrosswordLanguage, source: GameSource, words: [Word],
                     isLearned: (Word) -> Bool) -> Crossword {
        var answers: [Int: [Character]] = [:]
        for word in words { answers[word.id] = language.answer(word) }
        let suitable = words.filter { answers[$0.id] != nil }
        let learned = suitable.filter(isLearned)

        var others: [Word] = []
        if source == .mixed {
            let levels = CEFRLevel.allCases
            let current = levels.firstIndex(of: Planner.level) ?? 0
            for level in levels[...current].reversed() {
                others += suitable.filter { $0.cefrLevel == level && !isLearned($0) }
                if learned.count + others.count >= mixedPool { break }
            }
        }

        // Yerleştirme rastgele; en çok kelime sığan deneme kullanılır.
        var best: [CrosswordEntry] = []
        for _ in 0..<60 where best.count < targetCount {
            let shuffled = learned.shuffled()
            let order = source == .learned
                ? shuffled
                : Array(shuffled.prefix(3)) + (others + Array(shuffled.dropFirst(3))).shuffled()
            let entries = place(Array(order.prefix(mixedPool)), answers: answers, language: language)
            if entries.count > best.count { best = entries }
        }
        return trimmed(best, language: language)
    }

    private static func place(_ words: [Word], answers: [Int: [Character]],
                              language: CrosswordLanguage) -> [CrosswordEntry] {
        // nil: boş, "#": ipucu karesi
        var grid = [Character?](repeating: nil, count: maxRows * maxColumns)
        var entries: [CrosswordEntry] = []

        func isInside(_ row: Int, _ column: Int) -> Bool {
            row >= 0 && column >= 0 && row < maxRows && column < maxColumns
        }
        func isLetter(_ row: Int, _ column: Int) -> Bool {
            guard isInside(row, column), let value = grid[row * maxColumns + column] else { return false }
            return value != "#"
        }
        // Kelime buraya sığıyorsa kesiştiği harf sayısı, sığmıyorsa nil.
        func crossings(_ answer: [Character], row: Int, column: Int, isAcross: Bool) -> Int? {
            let (dr, dc) = isAcross ? (0, 1) : (1, 0)
            // İpucu karesi boş, son kare içeride olmalı; kelimenin devamına harf gelmemeli.
            guard isInside(row, column), grid[row * maxColumns + column] == nil,
                  isInside(row + dr * answer.count, column + dc * answer.count),
                  !isLetter(row + dr * (answer.count + 1), column + dc * (answer.count + 1)) else { return nil }
            var count = 0
            for (i, letter) in answer.enumerated() {
                let (r, c) = (row + dr * (i + 1), column + dc * (i + 1))
                if let value = grid[r * maxColumns + c] {
                    guard value == letter else { return nil }
                    count += 1
                } else if isLetter(r + dc, c + dr) || isLetter(r - dc, c - dr) {
                    return nil   // yan yana harfler istenmeyen kelimeler oluşturur
                }
            }
            return count
        }

        for word in words where entries.count < targetCount {
            guard let answer = answers[word.id], !entries.contains(where: { $0.answer == answer }) else { continue }
            var options: [(count: Int, row: Int, column: Int, isAcross: Bool)] = []
            for row in 0..<maxRows {
                for column in 0..<maxColumns {
                    for isAcross in [true, false] {
                        guard let count = crossings(answer, row: row, column: column, isAcross: isAcross) else { continue }
                        // İlk kelimeden sonrakiler en az bir kelimeyi kesmeli.
                        if entries.isEmpty || count > 0 { options.append((count, row, column, isAcross)) }
                    }
                }
            }
            guard let most = options.map(\.count).max(),
                  let spot = options.filter({ $0.count == most }).randomElement() else { continue }

            let entry = CrosswordEntry(word: word, clue: language.clue(word), answer: answer,
                                       clueCell: GridCell(row: spot.row, column: spot.column),
                                       isAcross: spot.isAcross)
            grid[spot.row * maxColumns + spot.column] = "#"
            for (cell, letter) in zip(entry.cells, answer) {
                grid[cell.row * maxColumns + cell.column] = letter
            }
            entries.append(entry)
        }
        return entries
    }

    // Kenardaki boş satır ve sütunları atar; kareler daha büyük görünür.
    private static func trimmed(_ entries: [CrosswordEntry], language: CrosswordLanguage) -> Crossword {
        let cells = entries.flatMap { [$0.clueCell] + $0.cells }
        let top = cells.map(\.row).min() ?? 0
        let left = cells.map(\.column).min() ?? 0
        let moved = entries.map { entry in
            CrosswordEntry(word: entry.word, clue: entry.clue, answer: entry.answer,
                           clueCell: GridCell(row: entry.clueCell.row - top, column: entry.clueCell.column - left),
                           isAcross: entry.isAcross)
        }
        return Crossword(entries: moved, language: language,
                         rows: (cells.map(\.row).max() ?? 0) - top + 1,
                         columns: (cells.map(\.column).max() ?? 0) - left + 1)
    }
}
