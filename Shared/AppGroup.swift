import Foundation

// Uygulama ve widget'ın ortak kullandığı alan.
nonisolated enum AppGroup {
    static let id = "group.com.burakdw.dailyword"
    static let wordKey = "word"
    static let meaningKey = "meaning"

    static var defaults: UserDefaults? { UserDefaults(suiteName: id) }
}
