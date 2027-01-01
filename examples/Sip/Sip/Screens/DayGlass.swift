import SwiftUI

/// The signature of the app: a tumbler filled from the bottom, first drink first, with a label beside every layer.
struct DayGlass: View {
    let day: Day
    let ink: Color
    let quiet: Color
    var height = 372.0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 20) {
                Tumbler(day: day, ink: ink).frame(maxWidth: 220).frame(height: height)
                ForEach(day.drinks.reversed()) { label($0) }
                if day.drinks.isEmpty { emptyHint }
            }
        } else {
            HStack(alignment: .top, spacing: 20) {
                Tumbler(day: day, ink: ink).frame(maxWidth: 210)
                ZStack(alignment: .topLeading) {
                    Color.clear
                    let goal = Tumbler.surface(of: day.goal, in: day, height: height)
                    if !places.contains(where: { abs($0.center - goal) < 34 }) {
                        Text("\(day.goal.grouped) ml").font(.footnote).monospacedDigit().foregroundStyle(quiet)
                            .alignmentGuide(.top) { $0[VerticalAlignment.center] - goal }
                    }
                    if day.drinks.isEmpty { emptyHint.alignmentGuide(.top) { $0[VerticalAlignment.center] - height * 0.6 } }
                    ForEach(places, id: \.drink.id) { place in
                        label(place.drink).alignmentGuide(.top) { $0[VerticalAlignment.center] - place.center }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: height)
        }
    }

    private var emptyHint: some View {
        Text("Nothing yet. Start with a glass of water.").foregroundStyle(quiet)
    }

    private func label(_ drink: Drink) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(drink.name).font(.body.weight(.semibold))
            Text("\(drink.milliliters) ml, \(clock(drink.hour))").font(.footnote).monospacedDigit().foregroundStyle(quiet)
        }
        .accessibilityElement(children: .combine)
    }

    /// The middle of every layer, pushed apart where layers are thin. Only the latest drinks fit beside the glass.
    private var places: [(drink: Drink, center: Double)] {
        var result: [(drink: Drink, center: Double)] = []
        var total = 0
        let hidden = max(0, day.drinks.count - 6)
        for (index, drink) in day.drinks.enumerated() {
            let middle = Tumbler.surface(of: total + drink.milliliters / 2, in: day, height: height)
            total += drink.milliliters
            if index >= hidden { result.append((drink, min(middle, (result.last?.center ?? .infinity) - 44))) }
        }
        return result
    }
}

private struct Tumbler: View {
    let day: Day
    let ink: Color

    private let water = Color(light: 0x2A93AE, dark: 0x3CA9C4)
    private let sparkling = Color(light: 0x8FD3DC, dark: 0x8FD3DC)
    private let tea = Color(light: 0xC3C85F, dark: 0xB9BF58)
    private let light = Color(light: 0xFFFFFF, dark: 0xFFFFFF)

    nonisolated static func surface(of amount: Int, in day: Day, height: Double) -> Double {
        let floor = height - 50, rim = 44.0
        return floor - (floor - rim) * Double(amount) / Double(max(day.goal, day.total))
    }

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, curve = w * 0.055
            func inset(_ y: Double) -> Double { w * 0.13 * (y / h) }
            /// A slice of the glass between two heights. Its edges bend, because we look slightly from above.
            func slice(_ top: Double, _ bottom: Double, _ wall: Double) -> Path {
                Path { p in
                    let l = inset(top) + wall, r = w - l, bl = inset(bottom) + wall, br = w - bl
                    p.move(to: CGPoint(x: l, y: top))
                    p.addCurve(to: CGPoint(x: r, y: top), control1: CGPoint(x: l + w * 0.05, y: top + curve * 1.33), control2: CGPoint(x: r - w * 0.05, y: top + curve * 1.33))
                    p.addLine(to: CGPoint(x: br, y: bottom))
                    p.addCurve(to: CGPoint(x: bl, y: bottom), control1: CGPoint(x: br - w * 0.05, y: bottom + curve * 1.33), control2: CGPoint(x: bl + w * 0.05, y: bottom + curve * 1.33))
                    p.closeSubpath()
                }
            }
            func ellipse(_ y: Double, _ wall: Double) -> Path {
                let l = inset(y) + wall
                return Path(ellipseIn: CGRect(x: l, y: y - curve, width: w - 2 * l, height: curve * 2))
            }
            let rim = curve + 2, floor = h - 50, foot = h - 24

            // Shadow and the colored light that falls through the glass
            context.drawLayer { shadow in
                shadow.addFilter(.blur(radius: 6))
                shadow.fill(Path(ellipseIn: CGRect(x: w * 0.13, y: foot - 2, width: w * 0.74, height: 14)), with: .color(ink.opacity(0.28)))
                if !day.drinks.isEmpty {
                    shadow.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: foot + 2, width: w * 0.5, height: 10)), with: .color(water.opacity(0.6)))
                }
            }
            context.fill(slice(rim, foot, 0), with: .color(light.opacity(0.35)))
            context.fill(slice(floor + 3, foot, 2), with: .linearGradient(Gradient(colors: [water.opacity(0.16), light.opacity(0.75), water.opacity(0.28)]),
                                                                         startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))

            // Liquid, from the last drink down, so that every lower layer covers the one above
            var total = day.total
            for (index, drink) in day.drinks.enumerated().reversed() {
                let top = Self.surface(of: total, in: day, height: h)
                let color = drink.name == "Green tea" ? tea : drink.name == "Sparkling water" ? sparkling : water
                let body = slice(top, floor, 7)
                context.fill(body, with: .color(color))
                context.fill(body, with: .linearGradient(Gradient(colors: [light.opacity(0.22), light.opacity(0)]),
                                                         startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: top + 70)))
                if drink.name == "Sparkling water" {
                    let bottom = Self.surface(of: total - drink.milliliters, in: day, height: h)
                    for n in 0..<34 {
                        let x = 0.13 + 0.74 * scatter(n)
                        let y = scatter(n, 1), r = 1.2 + Double(n % 4) * 0.7
                        let center = CGPoint(x: w * x, y: top + 16 + (bottom - top - 14) * y)
                        context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)), with: .color(light.opacity(0.9)), lineWidth: 1)
                    }
                }
                if index == day.drinks.count - 1 {
                    context.fill(ellipse(top, 7), with: .color(color))
                    context.fill(ellipse(top, 7), with: .color(light.opacity(0.45)))
                    context.stroke(ellipse(top, 7), with: .color(light.opacity(0.7)), lineWidth: 1)
                }
                total -= drink.milliliters
            }

            // Roundness: dark toward the walls, one long reflection
            let inside = slice(rim, floor, 7)
            context.fill(inside, with: .linearGradient(Gradient(stops: [
                .init(color: ink.opacity(0.2), location: 0), .init(color: ink.opacity(0), location: 0.22),
                .init(color: ink.opacity(0), location: 0.7), .init(color: ink.opacity(0.24), location: 1),
            ]), startPoint: CGPoint(x: w * 0.04, y: 0), endPoint: CGPoint(x: w * 0.96, y: 0)))
            func streak(_ x: Double, _ width: Double, _ from: Double, _ to: Double, _ opacity: Double) {
                let path = Path { p in
                    p.move(to: CGPoint(x: inset(from) + x, y: from))
                    p.addLine(to: CGPoint(x: inset(to) + x, y: to))
                }
                context.stroke(path, with: .linearGradient(Gradient(colors: [light.opacity(opacity), light.opacity(opacity * 0.25)]),
                                                           startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: to)), style: .init(lineWidth: width, lineCap: .round))
            }
            streak(w * 0.15, 9, rim + 34, floor - 36, 0.6)
            streak(w * 0.235, 3, rim + 46, floor - 90, 0.45)

            // Glass edges
            context.stroke(slice(rim, foot, 0), with: .color(ink.opacity(0.22)), lineWidth: 1.5)
            context.stroke(ellipse(rim, 0), with: .color(ink.opacity(0.35)), lineWidth: 2)
            let goal = Self.surface(of: day.goal, in: day, height: h)
            context.stroke(Path { $0.move(to: CGPoint(x: w - inset(goal) - 20, y: goal)); $0.addLine(to: CGPoint(x: w, y: goal)) },
                           with: .color(ink.opacity(0.55)), lineWidth: 1.5)
        }
        .accessibilityLabel("\(day.total.grouped) of \(day.goal.grouped) milliliters")
    }
}

/// One past day as a small glass. A full one means the goal was reached.
struct MiniGlass: View {
    let share: Double
    let isToday: Bool
    let outline: Color
    private let water = Color(light: 0x2A93AE, dark: 0x3CA9C4)

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, slope = w * 0.16
            let glass = Path { p in
                p.move(to: CGPoint(x: 1, y: 1))
                p.addLine(to: CGPoint(x: 1 + slope, y: h - 1))
                p.addLine(to: CGPoint(x: w - 1 - slope, y: h - 1))
                p.addLine(to: CGPoint(x: w - 1, y: 1))
            }
            var liquid = context
            liquid.clip(to: glass)
            let top = (h - 3) * (1 - min(share, 1)) + 1
            liquid.fill(Path(CGRect(x: 0, y: top, width: w, height: h)), with: .color(water.opacity(isToday ? 1 : 0.5)))
            context.stroke(glass, with: .color(outline.opacity(isToday ? 1 : 0.6)), style: .init(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }
}
