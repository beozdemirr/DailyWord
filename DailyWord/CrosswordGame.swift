import SwiftUI

// MARK: - Çengel bulmaca ekranı

struct CrosswordGame: View {
    let puzzle: Crossword
    let session: GameSession
    let finish: () -> Void
    @State private var letters: [GridCell: Character] = [:]
    @State private var solved: Set<Int> = []      // entries içindeki sıra
    @State private var current = 0                // seçili kelime
    @State private var selected: GridCell?        // yazılacak kare
    @State private var confirmsFinish = false

    private var entry: CrosswordEntry { puzzle.entries[current] }
    private var isComplete: Bool { solved.count == puzzle.entries.count }

    var body: some View {
        VStack(spacing: 12) {
            if puzzle.entries.isEmpty {
                Text("Bu kelimelerle bulmaca kurulamadı.").foregroundStyle(.secondary)
            } else {
                grid
                clueBar
                if isComplete {
                    Button("Sonucu gör", action: finish).buttonStyle(.filled)
                } else {
                    keyboard
                    HStack(spacing: 10) {
                        Button("Harf göster", action: revealLetter)
                        Button("Bitir") { confirmsFinish = true }
                    }
                    .buttonStyle(.soft)
                }
            }
        }
        .onAppear {
            if selected == nil, !puzzle.entries.isEmpty { select(0) }
        }
        .sensoryFeedback(.success, trigger: solved.count)
        .sensoryFeedback(trigger: wrongCells.isEmpty) { _, isEmpty in isEmpty ? nil : .error }
        .confirmationDialog("Bulmaca bitsin mi?", isPresented: $confirmsFinish, titleVisibility: .visible) {
            Button("Bitir", role: .destructive, action: giveUp)
            Button("Devam et", role: .cancel) {}
        } message: {
            Text("Çözmediğin kelimeler yanlış sayılır.")
        }
    }

    // MARK: Kareler

    private var grid: some View {
        let clues = Dictionary(puzzle.entries.enumerated().map { ($0.element.clueCell, $0.offset) },
                               uniquingKeysWith: { first, _ in first })
        let answers = Set(puzzle.entries.flatMap(\.cells))
        let locked = lockedCells
        let wrong = wrongCells
        let active = Set(entry.cells)
        let gap: CGFloat = 3

        return GeometryReader { area in
            let size = (area.size.width - gap * CGFloat(puzzle.columns - 1)) / CGFloat(puzzle.columns)
            VStack(spacing: gap) {
                ForEach(0..<puzzle.rows, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<puzzle.columns, id: \.self) { column in
                            let cell = GridCell(row: row, column: column)
                            Group {
                                if let index = clues[cell] {
                                    clueSquare(index, size: size)
                                } else if answers.contains(cell) {
                                    letterSquare(cell, size: size,
                                                 fill: fill(cell, locked: locked, wrong: wrong, active: active),
                                                 ink: ink(cell, locked: locked, wrong: wrong))
                                } else {
                                    Color.clear
                                }
                            }
                            .frame(width: size, height: size)
                        }
                    }
                }
            }
        }
        .aspectRatio(CGFloat(puzzle.columns) / CGFloat(puzzle.rows), contentMode: .fit)
        .frame(maxWidth: CGFloat(puzzle.columns) * 48)
    }

    private func clueSquare(_ index: Int, size: CGFloat) -> some View {
        let item = puzzle.entries[index]
        // En uzun sözcük bölünmeden sığsın; ipucunun tamamı aşağıda büyük yazar.
        let longest = item.clue.split(separator: " ").map(\.count).max() ?? 1
        let font = min(11, max(6, size * 0.9 / (CGFloat(longest) * 0.56)))
        return Button { select(index) } label: {
            VStack(spacing: 1) {
                Text(item.clue)
                    .font(.system(size: font, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                Image(systemName: item.isAcross ? "arrow.right" : "arrow.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .foregroundStyle(Theme.gameInk)
            .frame(width: size, height: size)
            .background(Theme.game, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                if index == current {
                    RoundedRectangle(cornerRadius: 7).stroke(Theme.tint, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("İpucu: \(item.clue), \(item.answer.count) harf, \(direction(item))")
    }

    private func letterSquare(_ cell: GridCell, size: CGFloat, fill: Color, ink: Color) -> some View {
        Button { tap(cell) } label: {
            Text(letters[cell].map { String($0) } ?? "")
                .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background(fill, in: RoundedRectangle(cornerRadius: 7))
                .overlay {
                    // Kırmızı kelimede de hangi karenin seçili olduğu belli olsun.
                    if cell == selected {
                        RoundedRectangle(cornerRadius: 7).stroke(Theme.tint, lineWidth: 2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(letters[cell].map { String($0) } ?? "Boş kare")
    }

    private func fill(_ cell: GridCell, locked: Set<GridCell>, wrong: Set<GridCell>, active: Set<GridCell>) -> Color {
        // Yanlış kelime, seçili ve çözülmüş kareleriyle birlikte bütünüyle kırmızı görünür.
        if wrong.contains(cell) { return Theme.wrong }
        if locked.contains(cell) { return Theme.correct }
        if cell == selected { return Theme.brand }
        return active.contains(cell) ? Theme.activeRow : Theme.row
    }

    private func ink(_ cell: GridCell, locked: Set<GridCell>, wrong: Set<GridCell>) -> Color {
        if wrong.contains(cell) { return Theme.wrongInk }
        if locked.contains(cell) { return Theme.correctInk }
        return cell == selected ? .white : Theme.ink
    }

    // Çözülen kelimelerin kareleri artık değişmez.
    private var lockedCells: Set<GridCell> {
        Set(solved.flatMap { puzzle.entries[$0].cells })
    }

    // Tamamen doldurulmuş ama doğru olmayan kelime
    private func isWrong(_ index: Int) -> Bool {
        !solved.contains(index) && puzzle.entries[index].cells.allSatisfy { letters[$0] != nil }
    }

    // Yanlış kelimenin bütün kareleri. Hangi harfin hatalı olduğu söylenmez,
    // yoksa cevap harf denenerek bulunabilirdi.
    private var wrongCells: Set<GridCell> {
        Set(puzzle.entries.indices.filter { isWrong($0) }.flatMap { puzzle.entries[$0].cells })
    }

    // MARK: İpucu ve tuşlar

    private var clueBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.clue).font(.headline).lineLimit(2).minimumScaleFactor(0.7)
                if isWrong(current) {
                    Label("Yanlış, tekrar dene", systemImage: "xmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.badge)
                } else {
                    Text("\(entry.word.partOfSpeech) · \(entry.answer.count) harf · \(direction(entry))")
                        .font(.footnote).foregroundStyle(Theme.brandSoft)
                }
            }
            Spacer(minLength: 0)
            Text("\(solved.count) / \(puzzle.entries.count)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.brandSoft)
                .accessibilityLabel("\(puzzle.entries.count) kelimeden \(solved.count) tanesi çözüldü")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16))
    }

    private func direction(_ item: CrosswordEntry) -> String {
        item.isAcross ? "sağa" : "aşağı"
    }

    private var keyboard: some View {
        let rows = puzzle.language.keyRows
        return VStack(spacing: 6) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: 4) {
                    ForEach(rows[index], id: \.self) { letter in
                        Button { write(letter) } label: { key { Text(String(letter)) } }
                    }
                    if index == rows.count - 1 {
                        Button(action: deleteLetter) { key { Image(systemName: "delete.left.fill") } }
                            .accessibilityLabel("Sil")
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func key<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .font(.system(.body, design: .rounded).weight(.semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: 40, minHeight: 42)
            .background(Theme.row, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
    }

    // MARK: Oynanış

    // Kelimeyi seçer, ilk boş karesine gider.
    private func select(_ index: Int) {
        current = index
        let locked = lockedCells
        let open = puzzle.entries[index].cells.filter { !locked.contains($0) }
        selected = open.first { letters[$0] == nil } ?? open.first
    }

    private func tap(_ cell: GridCell) {
        let owners = puzzle.entries.indices.filter { puzzle.entries[$0].cells.contains(cell) }
        if cell == selected || !owners.contains(current) {
            // Kesişim karesine ikinci dokunuş diğer kelimeye geçirir.
            current = owners.first { $0 != current } ?? current
        }
        if lockedCells.contains(cell) {
            select(current)      // çözülmüş kareye yazılmaz; kelimenin boş karesine geç
        } else {
            selected = cell
        }
    }

    private func write(_ letter: Character) {
        guard let cell = selected, !lockedCells.contains(cell) else { return }
        letters[cell] = letter
        update(after: cell)
    }

    private func deleteLetter() {
        let locked = lockedCells
        guard let cell = selected, !locked.contains(cell) else { return }
        if letters[cell] != nil {
            letters[cell] = nil
        } else if let previous = entry.cells.prefix(while: { $0 != cell }).last(where: { !locked.contains($0) }) {
            letters[previous] = nil
            selected = previous
        }
    }

    // Yardım alınan kelime bilinmemiş sayılır.
    private func revealLetter() {
        guard let cell = selected, !lockedCells.contains(cell),
              let position = entry.cells.firstIndex(of: cell) else { return }
        session.record(entry.word, isCorrect: false)
        letters[cell] = entry.answer[position]
        update(after: cell)
    }

    // Yazılan harften sonra çözülenleri işaretler ve sıradaki kareye geçer.
    private func update(after cell: GridCell) {
        for (index, item) in puzzle.entries.enumerated() where !solved.contains(index) {
            if zip(item.cells, item.answer).allSatisfy({ letters[$0.0] == $0.1 }) {
                solved.insert(index)
                session.record(item.word, isCorrect: true)
            }
        }

        if isComplete {
            selected = nil
        } else if solved.contains(current) {
            if let next = puzzle.entries.indices.first(where: { !solved.contains($0) }) { select(next) }
        } else {
            let locked = lockedCells
            let rest = entry.cells.drop(while: { $0 != cell }).dropFirst()
            if let next = rest.first(where: { !locked.contains($0) }) {
                selected = next
            } else if locked.contains(cell) {
                select(current)
            }
        }
    }

    private func giveUp() {
        for (index, item) in puzzle.entries.enumerated() where !solved.contains(index) {
            session.record(item.word, isCorrect: false)
        }
        finish()
    }
}
