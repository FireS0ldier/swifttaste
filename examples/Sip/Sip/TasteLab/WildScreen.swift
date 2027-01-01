#if DEBUG
import CoreText
import SwiftUI

/// Level 4: the number is the glass. Its digits fill up while you drink, and the drinks pile up below.
struct WildScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let air = Color(light: 0xD9FF3F, dark: 0x0B0D05)
    private let hollow = Color(light: 0xB9E01F, dark: 0x262C0E)
    private let liquid = Color(light: 0x2B2BFF, dark: 0xD9FF3F)
    private let foam = Color(light: 0x8C8CFF, dark: 0x8FAE1E)
    private let ink = Color(light: 0x0B0D05, dark: 0xD9FF3F)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        heading
                        digits.frame(height: 300)
                        ForEach(day.drinks.reversed()) { pill($0) }
                        streak
                    }
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Always in reach, also on the short outer display of a folding phone.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton.padding(.horizontal, 20).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .trailing).background(air)
                }
            } else {
                let wide = width == .regular
                let layout = wide ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 32)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                VStack(alignment: .leading, spacing: 12) {
                    heading
                    layout {
                        digits.frame(maxWidth: .infinity, maxHeight: .infinity)
                        pile.frame(maxWidth: wide ? 350 : .infinity).frame(height: 236)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .foregroundStyle(ink)
        .background(air.ignoresSafeArea())
    }

    private var heading: some View {
        Text(day.left > 0 ? "\(day.title). Milliliters missing:" : "\(day.title). Full to the brim.").font(.title2.weight(.bold)).padding(.top, 8)
    }

    private var streak: some View { Text("\(day.streak) full days in a row").font(.subheadline.weight(.semibold)) }

    private var digits: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let phase = reduceMotion ? 0.9 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let number = BigNumber.path(String(day.left), in: CGRect(origin: .zero, size: size))
                context.fill(number, with: .color(hollow))
                var glass = context
                glass.clip(to: number)
                func wave(_ lift: Double, _ speed: Double, _ shift: Double) -> Path {
                    let surface = size.height * (1 - min(max(day.fraction, 0.03), 1.05)) - lift
                    return Path { p in
                        p.move(to: CGPoint(x: 0, y: size.height))
                        for step in 0...60 {
                            let x = Double(step) / 60
                            p.addLine(to: CGPoint(x: size.width * x, y: surface + sin(x * 7.5 + phase * speed + shift) * 9 + sin(x * 13 - phase * speed * 0.7) * 4))
                        }
                        p.addLine(to: CGPoint(x: size.width, y: size.height))
                        p.closeSubpath()
                    }
                }
                glass.fill(wave(12, 0.9, 2), with: .color(foam))
                glass.fill(wave(0, 1.3, 0), with: .color(liquid))
                for n in 0..<34 where day.fraction > 0.03 { // bubbles rise and start again at the bottom
                    let x = scatter(n), r = 2.5 + Double(n % 5) * 1.8
                    let way = (scatter(n, 1) + phase * (0.02 + Double(n % 3) * 0.008)).truncatingRemainder(dividingBy: 1)
                    let y = size.height - way * (size.height * day.fraction - 26)
                    glass.fill(Path(ellipseIn: CGRect(x: x * size.width - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(air.opacity(0.9)))
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.8), value: day.total)
        .accessibilityElement()
        .accessibilityLabel("\(day.left.grouped) milliliters left, \(day.total.grouped) of \(day.goal.grouped) done")
    }

    /// The last four drinks, dropped on a heap. Older ones are only counted.
    private var pile: some View {
        let recent = Array(day.drinks.suffix(4))
        let places: [(x: Double, y: Double, turn: Double)] = [(0, 176, -3), (0.02, 116, 5), (0.01, 56, -6), (0.24, -6, 5)]
        return GeometryReader { proxy in
            ForEach(Array(recent.enumerated()), id: \.element.id) { index, drink in
                let place = places[index]
                pill(drink).rotationEffect(.degrees(place.turn)).offset(x: place.x * proxy.size.width, y: place.y)
            }
            if recent.isEmpty { Text("Bone dry. Pour the first one.").font(.title2.weight(.bold)).offset(y: 90) }
            VStack(alignment: .trailing, spacing: 14) {
                Text("\(day.total.grouped) of \(day.goal.grouped)\n\(day.streak) full days in a row").font(.footnote.weight(.semibold)).multilineTextAlignment(.trailing)
                addButton
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }

    private func pill(_ drink: Drink) -> some View {
        HStack(spacing: 8) {
            Text("\(drink.milliliters)").font(.title2.weight(.heavy)).monospacedDigit()
            Text(drink.name).font(.body.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
        }
        .foregroundStyle(air)
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .background(ink, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(drink.name), \(drink.milliliters) milliliters")
    }

    private var addButton: some View {
        Button(action: addDrink) {
            Image(systemName: "plus").font(.system(size: 40, weight: .heavy)).foregroundStyle(air)
                .frame(width: 104, height: 104).background(liquid, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a glass, 250 milliliters")
    }
}

/// The digits as one shape, stretched to fill a rectangle.
private enum BigNumber {
    static func path(_ text: String, in rect: CGRect) -> Path {
        let font = UIFont.systemFont(ofSize: 300, weight: .black, width: .compressed)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: -2]))
        let outline = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count), positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                if let shape = CTFontCreatePathForGlyph(font, glyph, nil) { outline.addPath(shape, transform: .init(translationX: position.x, y: position.y)) }
            }
        }
        let box = outline.boundingBoxOfPath
        guard box.width > 0, box.height > 0 else { return Path() }
        var fit = CGAffineTransform(translationX: rect.minX, y: rect.maxY).scaledBy(x: rect.width / box.width, y: -rect.height / box.height)
            .translatedBy(x: -box.minX, y: -box.minY)
        return Path(outline.copy(using: &fit) ?? outline)
    }
}
#endif
