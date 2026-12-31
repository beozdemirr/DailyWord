import SwiftUI

// MARK: - Ayarlar

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("level", store: AppGroup.defaults) private var level = "B1"
    @AppStorage("dailyCount", store: AppGroup.defaults) private var dailyCount = 5
    @AppStorage("changeMinutes", store: AppGroup.defaults) private var changeMinutes = 540
    @AppStorage("theme") private var theme = "system"
    @State private var showTest = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("İngilizce seviyesi", selection: $level) {
                        ForEach(CEFRLevel.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    Stepper("Günlük kelime: \(dailyCount)", value: $dailyCount, in: 1...10)
                    DatePicker("Değişim saati", selection: changeTime, displayedComponents: .hourAndMinute)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Kelime değişimi: \(Planner.intervalText(count: dailyCount))")
                        Text(slotTimes).foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                } footer: {
                    Text("Seviye veya kelime sayısı değişirse yeni plan yarından itibaren geçerli olur.")
                }
                Picker("Tema", selection: $theme) {
                    Text("Sistem").tag("system")
                    Text("Açık").tag("light")
                    Text("Koyu").tag("dark")
                }
                Button("Seviye testini yeniden başlat") { showTest = true }
            }
            .navigationTitle("Ayarlar")
            .toolbar { Button("Bitti") { dismiss() } }
            .onChange(of: level) { Planner.dropPlans(includingToday: false) }
            .onChange(of: dailyCount) { Planner.dropPlans(includingToday: false) }
            .fullScreenCover(isPresented: $showTest) { PlacementTestView() }
        }
    }

    // Kelimelerin değişeceği saatler: "09:00 · 11:30 · 14:00"
    private var slotTimes: String {
        let plan = DayPlan(day: Calendar.current.startOfDay(for: .now), wordIDs: Array(0..<dailyCount))
        return Planner.slots(for: plan)
            .map { slot in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: slot.date)
                return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
            }
            .joined(separator: " · ")
    }

    // Saat seçici Date ister; biz dakika olarak saklıyoruz.
    private var changeTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: changeMinutes / 60, minute: changeMinutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            changeMinutes = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
        }
    }
}

// MARK: - Seviye testi

private struct Question {
    let level: CEFRLevel
    let word: String
    let answer: String
    let options: [String]

    // wrong: "|" ile ayrılmış üç yanlış seçenek
    init(_ level: CEFRLevel, _ word: String, _ answer: String, _ wrong: String) {
        self.level = level
        self.word = word
        self.answer = answer
        self.options = (wrong.split(separator: "|").map(String.init) + [answer]).shuffled()
    }
}

private func makeQuestions() -> [Question] {
    [
        Question(.a1, "water", "su", "ekmek|hava|ateş"),
        Question(.a1, "big", "büyük", "küçük|uzun|yeni"),
        Question(.a1, "happy", "mutlu", "yorgun|kızgın|aç"),
        Question(.a2, "borrow", "ödünç almak", "satın almak|geri vermek|saklamak"),
        Question(.a2, "expensive", "pahalı", "ucuz|boş|ağır"),
        Question(.a2, "journey", "yolculuk", "gazete|günlük|görev"),
        Question(.b1, "improve", "geliştirmek", "kanıtlamak|ithal etmek|etkilemek"),
        Question(.b1, "purpose", "amaç", "mor|satın alma|çaba"),
        Question(.b1, "reliable", "güvenilir", "rahat|ilgili|esnek"),
        Question(.b2, "reluctant", "isteksiz", "hevesli|ilgisiz|dikkatli"),
        Question(.b2, "thrive", "gelişip serpilmek", "hayatta kalmaya çalışmak|tehdit etmek|fırlatmak"),
        Question(.b2, "accurate", "doğru, kesin", "acil|yeterli|sert"),
        Question(.c1, "meticulous", "titiz", "dağınık|gizemli|cömert"),
        Question(.c1, "mitigate", "hafifletmek", "ertelemek|taklit etmek|şiddetlendirmek"),
        Question(.c1, "ubiquitous", "her yerde bulunan", "eşsiz|belirsiz|modası geçmiş"),
        Question(.c2, "obfuscate", "anlaşılmaz hâle getirmek", "açıklığa kavuşturmak|engellemek|küçümsemek"),
        Question(.c2, "ephemeral", "kısa ömürlü", "sonsuz|ruhani|salgın"),
        Question(.c2, "parsimonious", "aşırı tutumlu", "savurgan|barışçıl|kurnaz"),
    ]
}

struct PlacementTestView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("placementDone") private var placementDone = false
    @State private var questions = makeQuestions()
    @State private var index = 0
    @State private var correct: [CEFRLevel: Int] = [:]
    @State private var result = "A1"

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if index < questions.count {
                question(questions[index])
            } else {
                resultView
            }
            Spacer()
            Button("Testi kapat") {
                placementDone = true
                dismiss()
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.page)
    }

    @ViewBuilder
    private func question(_ q: Question) -> some View {
        ProgressBar(value: index, total: questions.count)
        VStack(spacing: 8) {
            Text("Bu kelimenin anlamı nedir?").foregroundStyle(Theme.brandSoft)
            BigWord(text: q.word)
        }
        .panel(Theme.brand, ink: .white)
        ForEach(q.options, id: \.self) { option in
            choice(option) { answer(option == q.answer) }
        }
        choice("Bilmiyorum") { answer(false) }
    }

    private func choice(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.soft)
    }

    @ViewBuilder
    private var resultView: some View {
        VStack(spacing: 4) {
            Text("Tahminî seviyen").foregroundStyle(Theme.brandSoft)
            Text(result).font(.system(size: 72, weight: .bold, design: .rounded))
        }
        .panel(Theme.brand, ink: .white)
        Text("Bu resmî bir dil yeterlilik sonucu değildir. İstersen değiştirebilirsin.")
            .foregroundStyle(.secondary)
        Picker("Seviye", selection: $result) {
            ForEach(CEFRLevel.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
        }
        .pickerStyle(.segmented)
        Button("Bu seviyeyle başla") { finish() }
            .buttonStyle(.filled)
    }

    private func answer(_ isCorrect: Bool) {
        if isCorrect { correct[questions[index].level, default: 0] += 1 }
        index += 1
        if index == questions.count { result = estimate().rawValue }
    }

    // A1'den başlayıp 3 sorudan en az 2'si bilinen son seviye.
    private func estimate() -> CEFRLevel {
        var estimated = CEFRLevel.a1
        for level in CEFRLevel.allCases {
            if correct[level, default: 0] < 2 { break }
            estimated = level
        }
        return estimated
    }

    private func finish() {
        AppGroup.defaults?.set(result, forKey: "level")
        // İlk testte bugünden, sonraki testlerde yarından geçerli.
        Planner.dropPlans(includingToday: !placementDone)
        placementDone = true
        dismiss()
    }
}
