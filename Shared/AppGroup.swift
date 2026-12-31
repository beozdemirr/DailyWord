import Foundation

// Uygulama ve widget'ın ortak kullandığı alan.
nonisolated enum AppGroup {
    static let id = "group.com.burakdw.dailyword"
    static let wordKey = "word"
    static let meaningKey = "meaning"

    // Testler gerçek plana dokunmamak için bunu ayrı bir alanla değiştirir.
    nonisolated(unsafe) static var defaults = UserDefaults(suiteName: id)
}
