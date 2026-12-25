#if DEBUG
import SwiftUI

/// Runs instead of the real app when `-swifttaste <level>` is passed.
struct TasteLabApp: App {
    static var isActive: Bool { UserDefaults.standard.string(forKey: "swifttaste") != nil }

    @State private var log = DrinkLog(day: labDay)

    var body: some Scene {
        WindowGroup { TasteLab(log: log) }
    }

    private static var labDay: Day {
        let settings = UserDefaults.standard
        if settings.bool(forKey: "swifttasteEmpty") { return Day(drinks: []) }
        return settings.string(forKey: "swifttasteFill").flatMap(Double.init).map(Day.sample(percent:)) ?? .sample
    }
}

/// Shows one level, chosen by the launch argument `-swifttaste <level>`.
struct TasteLab: View {
    let log: DrinkLog
    private let level = UserDefaults.standard.string(forKey: "swifttaste") ?? "pro"
    private let isBottom = UserDefaults.standard.bool(forKey: "swifttasteBottom")

    var body: some View {
        screen.task { if isBottom { await scrollToEnd() } }
    }

    @ViewBuilder private var screen: some View {
        switch level {
        case "before": BeforeScreen(day: log.day, addDrink: log.add)
        case "basic": BasicScreen(day: log.day, addDrink: log.add)
        case "bold": BoldScreen(day: log.day, addDrink: log.add)
        case "wild": WildScreen(day: log.day, addDrink: log.add)
        default: ProScreen(day: log.day, addDrink: log.add)
        }
    }
}

/// Scrolls the longest list or scroll view to its end. `defaultScrollAnchor` would be shorter, but `List` ignores it.
@MainActor
func scrollToEnd() async {
    func scrollViews(in view: UIView) -> [UIScrollView] {
        (view as? UIScrollView).map { [$0] } ?? view.subviews.flatMap(scrollViews)
    }
    for _ in 0..<3 { // lists correct their estimated height on the way down
        try? await Task.sleep(for: .milliseconds(300))
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard let longest = windows.flatMap(scrollViews).max(by: { $0.contentSize.height < $1.contentSize.height }) else { return }
        let end = longest.contentSize.height + longest.adjustedContentInset.bottom - longest.bounds.height
        longest.contentOffset.y = max(end, -longest.adjustedContentInset.top)
    }
}
#endif
