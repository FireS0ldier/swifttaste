# The lab

The lab shows all levels in the real app without touching the real screen or real data.

1. Work on a branch or a copy. Never point the lab at a production store, account or iCloud container.
2. Put everything in one folder named `TasteLab/`, inside `#if DEBUG`. `taste.py check` knows this folder holds several palettes.
3. Give all levels one shared input: a `struct` with the data, and one with the actions as closures. That guarantees same content and same functions.
4. Choose the level with a launch argument. `taste.py shoot` passes these:

| Argument | Variant | Meaning |
|---|---|---|
| `-swifttaste <level>` | always | `before`, `basic`, `pro`, `bold`, `wild` |
| `-swifttasteEmpty YES` | `empty` | no entries, for the empty state |
| `-swifttasteFill <percent>` | `fill50` | the main value at this share of its goal; may be above 100 |
| `-swifttasteBottom YES` | `bottom` | scrolled to the end |
| `-swifttasteTargets YES` | `taste.py targets` | write the size of every button |

## Start before the real app

Swapping a view is too late if `App.init` opens a store, the keychain, iCloud or a service: that code has already run. Choose the app instead, and move `@main` to a launcher:

```swift
@main @MainActor
enum Launcher {
    static func main() {
        #if DEBUG
        if TasteLabApp.isActive { return TasteLabApp.main() }
        #endif
        MyApp.main()
    }
}
```

```swift
#if DEBUG
/// Runs instead of the real app, so nothing real is opened.
struct TasteLabApp: App {
    static var isActive: Bool { UserDefaults.standard.string(forKey: "swifttaste") != nil }

    var body: some Scene {
        WindowGroup { TasteLab() }
    }
}

struct TasteLab: View {
    private let level = UserDefaults.standard.string(forKey: "swifttaste") ?? "before"
    private let isBottom = UserDefaults.standard.bool(forKey: "swifttasteBottom")

    var body: some View {
        screen.task {
            if isBottom { await scrollToEnd() }
            if UserDefaults.standard.bool(forKey: "swifttasteTargets") { await writeTargets() }
        }
    }

    @ViewBuilder private var screen: some View {
        switch level {
        case "basic": BasicScreen(data: data, actions: actions)
        case "pro": ProScreen(data: data, actions: actions)
        case "bold": BoldScreen(data: data, actions: actions)
        case "wild": WildScreen(data: data, actions: actions)
        default: CurrentScreen()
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
```

Without the argument the real app starts, also when you tap its icon. If that must not happen in the Simulator, for example because it would sync real data, let `isActive` return `true` there and remove the branch afterwards. If the current screen needs a store, give it one that lives in memory only and replace network services with stubs.

## Comparable pictures

5. Use sample data with a fixed date and time, so screenshots are comparable. If the real screen uses `.now`, choose sample data that also looks right on a Monday. Set the status bar to the same time with `shoot --clock`.
6. Include one long name and one four-digit number.
7. Keep the real tab bar or navigation around the screen. A design that only works without them does not work.
8. `@AppStorage` and `UserDefaults` survive between launches. Pin such settings with launch arguments after `--`, or reinstall the app before the final pictures.

## Swift 6 with main-actor default isolation

SwiftUI calls some code off the main thread while it animates. Code that belongs to the main actor then crashes, and no still screenshot shows it.

- Custom shapes: `nonisolated struct Wave: Shape`.
- Light and dark colors: mark the closure `@Sendable` and use plain numbers inside.

```swift
extension Color {
    nonisolated init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { @Sendable traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}
```

`examples/Sip` in the SwiftTaste repository is a complete lab.
