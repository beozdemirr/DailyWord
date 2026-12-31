import SwiftUI

@main
struct DailyWordApp: App {
    @State private var store = WordStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
