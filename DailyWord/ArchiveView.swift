import SwiftUI

// MARK: - Kelime listesi

struct WordList: View {
    @Environment(WordStore.self) private var store
    let words: [Word]

    var body: some View {
        // Lazy: satırlar ekrana gelince kurulur, uzun listede akıcı kalır.
        LazyVStack(spacing: 0) {
            ForEach(words) { word in
                NavigationLink(value: word) {
                    HStack {
                        Text(word.englishWord).fontWeight(.semibold)
                        if store.isLearned(word) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("Öğrenildi")
                        }
                        Spacer()
                        Text(word.turkishMeaning).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if word.id != words.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 18)
        .background(cardColor, in: RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Kelime arşivi

private enum StatusFilter: String, CaseIterable {
    case all = "Hepsi", new = "Yeni", learned = "Öğrenildi"
}

struct ArchiveView: View {
    @Environment(WordStore.self) private var store
    @State private var status = StatusFilter.all
    @State private var level: CEFRLevel?      // nil: bütün seviyeler

    var body: some View {
        let list = filtered
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Durum", selection: $status) {
                    ForEach(StatusFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("\(list.count) kelime")
                        .font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    Picker("Seviye", selection: $level) {
                        Text("Tüm seviyeler").tag(CEFRLevel?.none)
                        ForEach(CEFRLevel.allCases, id: \.self) { Text($0.rawValue).tag(CEFRLevel?.some($0)) }
                    }
                }

                if list.isEmpty {
                    Text(status == .learned ? "Henüz öğrenilen kelime yok." : "Bu filtrede kelime yok.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    WordList(words: list)
                }
            }
            .padding(20)
        }
        .background(pageColor)
        .navigationTitle("Kelime arşivi")
    }

    private var filtered: [Word] {
        let list = store.words.filter { word in
            (level == nil || word.cefrLevel == level)
                && (status == .all || (status == .learned) == store.isLearned(word))
        }
        guard status == .learned else { return list }
        // Öğrenilenlerde en son öğrenilen üstte.
        return list.sorted { (store.learned[$0.id] ?? .distantPast) > (store.learned[$1.id] ?? .distantPast) }
    }
}
