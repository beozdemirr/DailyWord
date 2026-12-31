import SwiftUI

// MARK: - Kelime listesi

struct WordList: View {
    @Environment(WordStore.self) private var store
    let words: [Word]

    var body: some View {
        // Lazy: satırlar ekrana gelince kurulur, uzun listede akıcı kalır.
        LazyVStack(spacing: 8) {
            ForEach(words) { word in
                NavigationLink(value: word) {
                    HStack(spacing: 8) {
                        Text(word.englishWord).fontWeight(.semibold)
                            .foregroundStyle(Theme.ink)
                        let status = store.status(word)
                        if let icon = status.icon {
                            Image(systemName: icon)
                                .foregroundStyle(Theme.tint)
                                .accessibilityLabel(status.rawValue)
                        }
                        Spacer()
                        Text(word.turkishMeaning)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(minHeight: 54)
                    .background(Theme.row, in: RoundedRectangle(cornerRadius: 16))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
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
                    // Menüler renkli zeminde düğme gibi görünür.
                    Picker("Durum", selection: $status) {
                        Text("Tüm durumlar").tag(WordStatus?.none)
                        ForEach(WordStatus.allCases, id: \.self) { Text($0.rawValue).tag(WordStatus?.some($0)) }
                    }
                    .background(Theme.row, in: Capsule())
                    Spacer()
                    Picker("Seviye", selection: $level) {
                        Text("Tüm seviyeler").tag(CEFRLevel?.none)
                        ForEach(CEFRLevel.allCases, id: \.self) { Text($0.rawValue).tag(CEFRLevel?.some($0)) }
                    }
                    .background(Theme.row, in: Capsule())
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
        .background(Theme.page)
        .navigationTitle("Arşiv")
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
