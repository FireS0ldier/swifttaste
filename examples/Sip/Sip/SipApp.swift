import SwiftUI

/// Chooses the app before anything else runs, so the lab never opens what the real app opens.
@main @MainActor
enum Launcher {
    static func main() {
        #if DEBUG
        if TasteLabApp.isActive { return TasteLabApp.main() }
        #endif
        SipApp.main()
    }
}

struct SipApp: App {
    @State private var log = DrinkLog(day: .sample)

    var body: some Scene {
        WindowGroup {
            ProScreen(day: log.day, addDrink: log.add)
        }
    }
}
