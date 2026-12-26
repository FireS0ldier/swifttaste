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
        screen.task {
            if isBottom { await scrollToEnd() }
            if UserDefaults.standard.bool(forKey: "swifttasteTargets") { await writeTargets() }
        }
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

/// Writes the size of every button for `taste.py targets`. Bars and system controls bring their own tap area.
@MainActor
func writeTargets() async {
    struct Target: Encodable { let label: String; let width, height: Double }
    func targets(in item: NSObject) -> [Target] {
        // The name in front of "<", because the rest of a hosting view's name contains your own types.
        if item is UIControl || "\(type(of: item))".prefix(while: { $0 != "<" }).contains("Bar") { return [] }
        let nodes = item.accessibilityElements as? [NSObject] ?? []
        let size = item.accessibilityFrame.size
        let isButton = item.isAccessibilityElement && item.accessibilityTraits.contains(.button)
        return (isButton ? [Target(label: item.accessibilityLabel ?? "no label", width: size.width, height: size.height)] : [])
            + (nodes.isEmpty ? (item as? UIView)?.subviews ?? [] : nodes).flatMap(targets)
    }
    try? await Task.sleep(for: .seconds(1))
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    try? JSONEncoder().encode(windows.flatMap(targets)).write(to: .temporaryDirectory.appending(path: "swifttaste-targets.json"), options: .atomic)
}
#endif
