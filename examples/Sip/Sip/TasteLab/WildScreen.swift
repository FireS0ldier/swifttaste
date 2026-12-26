#if DEBUG
import SwiftUI

/// Level 4: the screen is the glass. Everything under water changes color.
struct WildScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let air = Color(light: 0xF7CBD6, dark: 0x140F2B)
    private let water = Color(light: 0x2036C9, dark: 0x3A50F0)
    private let ink = Color(light: 0x1A1B4B, dark: 0xFFC9D6)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var width
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 200

    var body: some View {
        if typeSize.isAccessibilitySize {
            // Large text has to scroll, so the glass is simply full.
            let blue = Color(hex: 0x2036C9)
            ScrollView { content(.white, inverse: blue) }
                .background(blue.ignoresSafeArea())
                // Always in reach, also on the short outer display of a folding phone.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton(.white, inverse: blue).padding(.horizontal, 24).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .trailing).background(blue)
                }
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
                let phase = reduceMotion ? 0.8 : timeline.date.timeIntervalSinceReferenceDate
                let surface = Wave(level: day.fraction, phase: phase)
                ZStack {
                    air.ignoresSafeArea()
                    Wave(level: day.fraction + 0.012, phase: phase * 0.7 + 2).fill(water.opacity(0.35)).ignoresSafeArea()
                    surface.fill(water).ignoresSafeArea()
                    content(ink, inverse: air)
                    content(.white, inverse: water)
                        .mask { surface.ignoresSafeArea() }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.8), value: day.total)
        }
    }

    private func content(_ color: Color, inverse: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(day.title), \(day.left > 0 ? "room for another" : "filled to the brim")").font(.title3.weight(.semibold)).padding(.top, 16)
            tightNumber(day.left.grouped).font(.system(size: figure, weight: .bold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.3)
                .frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
                .padding(.trailing, 14)
                .accessibilityLabel("\(day.left.grouped) milliliters left")
            if day.drinks.isEmpty {
                Text("The glass is empty. Pour the first one.").font(.title3.weight(.semibold))
            }
            bubbles(color).frame(maxWidth: .infinity).padding(.top, 20)
            Spacer(minLength: 8)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(day.streak) days in a row").font(.title3.weight(.bold))
                    Text("\(day.total.grouped) of \(day.goal.grouped) ml today").font(.subheadline.weight(.medium))
                }
                Spacer()
                if !typeSize.isAccessibilitySize { addButton(color, inverse: inverse) }
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    private func addButton(_ color: Color, inverse: Color) -> some View {
        Button(action: addDrink) {
            Image(systemName: "plus").font(.largeTitle.weight(.bold)).foregroundStyle(inverse)
                .frame(width: 88, height: 88).background(color, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a glass, 250 milliliters")
    }

    /// The last four drinks in two loose rows. Older ones are only counted, so the glass never overflows.
    private func bubbles(_ color: Color) -> some View {
        let recent = Array(day.drinks.suffix(4))
        // One row on wide displays: two rows would push the title off a short one.
        let layout = width == .regular && !typeSize.isAccessibilitySize ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: -14))
        return layout {
            HStack(alignment: .top, spacing: 10) {
                ForEach(recent.prefix(2)) { bubble($0, color) }
            }
            .offset(x: -14)
            HStack(alignment: .top, spacing: 10) {
                ForEach(recent.dropFirst(2)) { bubble($0, color) }
            }
            .offset(x: 18)
            if day.drinks.count > 4 {
                Text("and \(day.drinks.count - 4) more").font(.subheadline.weight(.medium)).padding(.top, 24)
            }
        }
    }

    private func bubble(_ drink: Drink, _ color: Color) -> some View {
        let size = 104 + Double(min(drink.milliliters, 600)) / 600 * 48
        return VStack(spacing: 0) {
            Text("\(drink.milliliters)").font(.title2.weight(.bold)).monospacedDigit()
            Text(drink.name).font(.caption.weight(.medium)).lineLimit(2).multilineTextAlignment(.center)
        }
        .minimumScaleFactor(0.5)
        .padding(12)
        .frame(width: size, height: size)
        .background(color.opacity(0.16), in: .circle)
        .overlay { Circle().strokeBorder(color.opacity(0.7), lineWidth: 1.5) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(drink.name), \(drink.milliliters) milliliters")
    }
}

private nonisolated struct Wave: Shape {
    var level: Double
    let phase: Double

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let surface = rect.height * (1 - min(max(level, 0.04), 0.94))
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            for step in 0...60 {
                let x = Double(step) / 60
                let ripple = sin(x * .pi * 2 + phase * 1.1) * 9 + sin(x * .pi * 3.4 - phase * 0.8) * 5
                path.addLine(to: CGPoint(x: rect.minX + rect.width * x, y: rect.minY + surface + ripple))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Tight numerals. The last digit keeps normal tracking, otherwise its right edge is clipped.
private func tightNumber(_ value: String) -> Text {
    Text("\(Text(String(value.dropLast())).tracking(-10))\(Text(String(value.suffix(1))))")
}
#endif
