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
                        let status = store.status(word)
                        if let icon = status.icon {
                            Image(systemName: icon)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(status.rawValue)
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

struct ArchiveView: View {
    @Environment(WordStore.self) private var store
    @State private var status: WordStatus?    // nil: bütün durumlar
    @State private var level: CEFRLevel?      // nil: bütün seviyeler

    var body: some View {
        let list = filtered
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Picker("Durum", selection: $status) {
                        Text("Tüm durumlar").tag(WordStatus?.none)
                        ForEach(WordStatus.allCases, id: \.self) { Text($0.rawValue).tag(WordStatus?.some($0)) }
                    }
                    Spacer()
                    Picker("Seviye", selection: $level) {
                        Text("Tüm seviyeler").tag(CEFRLevel?.none)
                        ForEach(CEFRLevel.allCases, id: \.self) { Text($0.rawValue).tag(CEFRLevel?.some($0)) }
                    }
                }

                Text("\(list.count) kelime")
                    .font(.footnote).foregroundStyle(.secondary)

                if list.isEmpty {
                    Text("Bu filtrede kelime yok.")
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
                && (status == nil || store.status(word) == status)
        }
        if status == nil || status == .new { return list }
        // Öğrenilmiş kelimelerde en son öğrenilen üstte.
        return list.sorted {
            (store.learned[$0.id]?.learnedAt ?? .distantPast) > (store.learned[$1.id]?.learnedAt ?? .distantPast)
        }
    }
}
