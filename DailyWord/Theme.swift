import SwiftUI

// MARK: - Renkler
// Kelimeler mor, tekrar yeşil, oyunlar turuncu.

enum Theme {
    static let brand = Color(hex: 0x534AB7)
    static let brandDeep = Color(hex: 0x3C3489)
    static let brandSoft = Color(hex: 0xCECBF6)      // mor kart üstündeki ikincil yazı
    static let review = Color(hex: 0x9FE1CB)
    static let reviewInk = Color(hex: 0x04342C)
    static let game = Color(hex: 0xF5C4B3)
    static let gameInk = Color(hex: 0x4A1B0C)
    static let badge = Color(hex: 0xFAC775)
    static let badgeInk = Color(hex: 0x412402)

    // Açık ve koyu temada değişenler
    static let tint = Color(light: 0x534AB7, dark: 0xAFA9EC)
    static let page = Color(light: 0xFFFFFF, dark: 0x121118)
    static let row = Color(light: 0xEEEDFE, dark: 0x26243A)
    static let activeRow = Color(light: 0xCECBF6, dark: 0x3C3489)  // bulmacada seçili kelime
    static let ink = Color(light: 0x26215C, dark: 0xFFFFFF)
    static let gameBar = Color(light: 0xD85A30, dark: 0xF5C4B3)   // açık zeminde okunan turuncu
    static let correct = Color(light: 0x9FE1CB, dark: 0x085041)
    static let correctInk = Color(light: 0x04342C, dark: 0xE1F5EE)
    static let wrong = Color(light: 0xF7C1C1, dark: 0x791F1F)
    static let wrongInk = Color(light: 0x501313, dark: 0xFCEBEB)
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

// MARK: - Ortak parçalar

// Dolgulu, basınca hafifçe küçülen düğme.
struct FilledButtonStyle: ButtonStyle {
    let fill: Color
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(fill, in: RoundedRectangle(cornerRadius: 16))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == FilledButtonStyle {
    static var filled: FilledButtonStyle { FilledButtonStyle(fill: Theme.brand, ink: .white) }
    static var soft: FilledButtonStyle { FilledButtonStyle(fill: Theme.row, ink: Theme.ink) }
    static var onBrand: FilledButtonStyle { FilledButtonStyle(fill: .white, ink: Theme.brandDeep) }
}

// Seviye etiketi
struct Badge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.badgeInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Theme.badge, in: Capsule())
    }
}

extension View {
    // Büyük renkli kart
    func panel(_ fill: Color, ink: Color) -> some View {
        foregroundStyle(ink)
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(fill, in: RoundedRectangle(cornerRadius: 28))
    }

    // Açık renkli satır veya kutu
    func softBox() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.row, in: RoundedRectangle(cornerRadius: 18))
    }
}

// Büyük kelime başlığı; uzun kelimede küçülür.
struct BigWord: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 44, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}
