#if DEBUG
import SwiftUI

/// Level 3: the day is a climb. The goal is the summit, every glass is a camp, the sun stands where it is right now.
struct BoldScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let night = Color(hex: 0x17163F)
    private let sun = Color(hex: 0xFFD3A1)
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 116
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                GeometryReader { screen in ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        title
                        Climb(day: day, lake: 70).frame(height: 340)
                            .mask(LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                            .padding(.leading, -24 - screen.safeAreaInsets.leading).padding(.trailing, -24 - screen.safeAreaInsets.trailing)
                        ForEach(day.drinks.reversed()) { camp($0) }
                        streak
                    }
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollClipDisabled() }
                .background(night.ignoresSafeArea())
                .safeAreaInset(edge: .bottom) { addButton.background(night) }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    title
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 16) {
                        if day.drinks.isEmpty { Text("The path is clear. Your first glass starts the climb.").font(.title3.weight(.medium)) }
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(day.drinks.suffix(4)) { camp($0).frame(maxWidth: .infinity, alignment: .leading) }
                        }
                        streak
                    }
                    .padding(.horizontal, 24)
                    addButton.padding(.top, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background { Climb(day: day, lake: 264).ignoresSafeArea() }
            }
        }
        .foregroundStyle(.white)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(day.title).font(.body.weight(.medium)).padding(.top, 12)
            Text(day.left.grouped).font(.system(size: figure, weight: .bold)).tracking(-5).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5).padding(.trailing, 5)
            Text(day.left > 0 ? "ml to the summit" : "You are on the summit").font(.title2.weight(.semibold)).padding(.top, -8)
        }
        .padding(.horizontal, typeSize.isAccessibilitySize ? 0 : 24)
        .accessibilityElement(children: .combine)
    }

    private func camp(_ drink: Drink) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(drink.milliliters)").font(.title2.weight(.bold)).monospacedDigit()
            Text(drink.name).font(.footnote.weight(.medium)).lineLimit(2)
            Text(clock(drink.hour)).font(.footnote).monospacedDigit().opacity(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(drink.name), \(drink.milliliters) milliliters, \(clock(drink.hour))")
    }

    private var streak: some View { Text("Summit reached \(day.streak) days in a row").font(.footnote).opacity(0.8) }

    private var addButton: some View {
        Button(action: addDrink) {
            Text("Add a glass, 250 ml").font(.body.weight(.semibold)).foregroundStyle(night)
                .frame(maxWidth: 480, minHeight: 56).background(sun, in: .capsule)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }
}

/// A mountain lake at dusk, drawn from the day: path, camps, sun.
private struct Climb: View {
    let day: Day
    /// Height of the water in points. Text stands on it, so it does not shrink on short displays.
    let lake: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width, horizon = size.height - lake
            drawLand(context, w, horizon)
            drawPath(context, w, horizon)

            // The lake mirrors the land in thin strips that sway a little
            let depth = size.height - horizon
            var y = 0.0
            while y < depth {
                let strip = 3 + y * 0.035
                var mirror = context
                mirror.clip(to: Path(CGRect(x: 0, y: horizon + y, width: w, height: strip + 0.5)))
                mirror.translateBy(x: sin(y * 0.55) * (1 + y * 0.05), y: 2 * horizon)
                mirror.scaleBy(x: 1, y: -1)
                drawLand(mirror, w, horizon)
                y += strip
            }
            let water = Path(CGRect(x: 0, y: horizon, width: w, height: depth))
            context.fill(water, with: .linearGradient(Gradient(stops: [
                .init(color: Color(hex: 0x1A1038).opacity(0.3), location: 0), .init(color: Color(hex: 0x150E33).opacity(0.72), location: 0.3),
                .init(color: Color(hex: 0x0E0A24).opacity(0.97), location: 1),
            ]), startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height)))
            for n in 0..<46 { // glitter under the sun
                let t = scatter(n, 2), half = (3 + 11 * scatter(n, 3)) * (1 - t * 0.4)
                let x = w * 0.24 + (scatter(n) - 0.5) * w * (0.1 + 0.16 * t)
                context.fill(Path(ellipseIn: CGRect(x: x - half, y: horizon + 4 + t * depth * 0.26, width: half * 2, height: 2)), with: .color(Color(hex: 0xFFDDB0).opacity(0.8 - t * 0.7)))
            }
        }
        .accessibilityLabel("\(day.total.grouped) of \(day.goal.grouped) milliliters climbed")
    }

    private func drawLand(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }
        func shape(_ points: [(Double, Double)]) -> Path { Path { $0.addLines(points.map(point)); $0.closeSubpath() } }
        func vertical(_ colors: [(UInt32, Double)], _ from: Double, _ to: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(stops: colors.map { .init(color: Color(hex: $0.0), location: $0.1) }), startPoint: point(0, from), endPoint: point(0, to))
        }

        // Sky
        context.fill(Path(CGRect(x: -20, y: 0, width: w + 40, height: h)), with: vertical(
            [(0x17163F, 0), (0x3A2665, 0.3), (0x8E3F78, 0.52), (0xE86A5E, 0.72), (0xFFA963, 0.87), (0xFFD79A, 1)], 0, 1))
        for n in 0..<60 {
            let x = scatter(n), y = scatter(n, 1) * 0.42
            let r = 0.5 + Double(n % 3) * 0.35
            context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.75 - y * 1.5)))
        }

        // Sun, lower the later it is
        let sun = point(0.24, 0.93 - 0.42 * min(max((20 - day.now) / 8, 0), 1)), radius = min(w * 0.115, 60)
        context.fill(Path(CGRect(x: -20, y: 0, width: w + 40, height: h)), with: .radialGradient(
            Gradient(colors: [Color(hex: 0xFFE2A8).opacity(0.85), Color(hex: 0xFF9A5C).opacity(0.35), .clear]), center: sun, startRadius: radius * 0.8, endRadius: radius * 5))
        context.fill(Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)), with: .color(Color(hex: 0xFFF3D2)))

        // Far ranges, paler the farther away
        context.fill(shape([(-0.05, 1), (-0.05, 0.84), (0.06, 0.8), (0.13, 0.83), (0.22, 0.78), (0.31, 0.83), (0.42, 0.76), (0.52, 0.81), (0.9, 0.74), (1.05, 0.8), (1.05, 1)]),
                     with: vertical([(0xD9697A, 0), (0xF5A477, 1)], 0.74, 1))
        context.fill(shape([(-0.05, 1), (-0.05, 0.88), (0.05, 0.9), (0.15, 0.85), (0.24, 0.9), (0.36, 0.84), (0.5, 0.9), (1.05, 0.86), (1.05, 1)]),
                     with: vertical([(0x9A4A7E, 0), (0xC9657B, 1)], 0.84, 1))

        // The mountain: a lit side, a side in shadow, ribs and snow
        let left = [(-0.12, 1.0), (0.05, 0.945), (0.17, 0.915), (0.27, 0.85), (0.35, 0.83), (0.44, 0.745), (0.5, 0.72), (0.57, 0.63), (0.62, 0.6), (0.69, 0.5)]
        let right = [(0.76, 0.575), (0.81, 0.59), (0.89, 0.68), (0.95, 0.7), (1.06, 0.79), (1.2, 1.0)]
        let spine = [(0.69, 0.5), (0.675, 0.57), (0.71, 0.64), (0.68, 0.72), (0.74, 0.8), (0.7, 0.89), (0.76, 1.0)]
        context.fill(shape(left + right), with: vertical([(0x4B2C6B, 0), (0x2C1D52, 1)], 0.5, 1))
        context.fill(shape(left + spine.dropFirst() + [(0.69, 1.0)]), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xC4586F), Color(hex: 0x8A4079), Color(hex: 0x5C3272)]), startPoint: point(0.1, 0.9), endPoint: point(0.75, 0.7)))
        for rib in [[(0.57, 0.63), (0.6, 0.74), (0.55, 0.84), (0.62, 1.0), (0.44, 1.0), (0.48, 0.86), (0.53, 0.75)],
                    [(0.44, 0.745), (0.45, 0.84), (0.39, 0.91), (0.42, 1.0), (0.26, 1.0), (0.33, 0.92), (0.4, 0.84)],
                    [(0.27, 0.85), (0.27, 0.92), (0.22, 1.0), (0.1, 1.0), (0.2, 0.93)]] {
            context.fill(shape(rib), with: .color(Color(hex: 0x4A2A68).opacity(0.5)))
        }
        for rib in [[(0.81, 0.59), (0.8, 0.7), (0.86, 0.8), (0.82, 1.0), (1.0, 1.0), (0.93, 0.82), (0.88, 0.7)]] {
            context.fill(shape(rib), with: .color(Color(hex: 0x1D143F).opacity(0.6)))
        }
        context.fill(shape([(0.69, 0.5), (0.62, 0.6), (0.57, 0.63), (0.545, 0.668), (0.585, 0.655), (0.6, 0.69), (0.632, 0.645), (0.655, 0.685), (0.692, 0.61), (0.675, 0.57)]),
                     with: vertical([(0xFFF0DC, 0), (0xFFC3A0, 1)], 0.5, 0.69))
        context.fill(shape([(0.69, 0.5), (0.675, 0.57), (0.692, 0.61), (0.725, 0.66), (0.745, 0.62), (0.785, 0.665), (0.8, 0.625), (0.835, 0.635), (0.81, 0.59), (0.76, 0.575)]),
                     with: vertical([(0xB99BD0, 0), (0x8468AD, 1)], 0.5, 0.67))

        // Haze over the valley
        context.drawLayer { haze in
            haze.addFilter(.blur(radius: 14))
            haze.fill(Path(ellipseIn: CGRect(x: -0.2 * w, y: 0.93 * h, width: 1.4 * w, height: 0.07 * h)), with: .color(Color(hex: 0xFFB98A).opacity(0.45)))
        }

        // Pines along the shore
        for n in 0..<64 {
            let t = Double(n) / 63, edge = abs(t - 0.45) * 2
            let wobble = scatter(n)
            let tall = (0.018 + 0.055 * edge * edge + 0.022 * wobble) * h, x = (t * 1.06 - 0.03) * w + wobble * 4, half = tall * 0.2 + 1.5
            var tree = Path()
            for tier in 0..<3 {
                let base = h - tall * (0.04 + 0.27 * Double(tier)), spread = half * (1 - 0.25 * Double(tier))
                tree.addLines([CGPoint(x: x - spread, y: base), CGPoint(x: x, y: base - tall * 0.46), CGPoint(x: x + spread, y: base)])
                tree.closeSubpath()
            }
            context.fill(tree, with: .color(Color(hex: 0x160E31)))
        }
        context.fill(Path(CGRect(x: -20, y: h - 4, width: w + 40, height: 5)), with: .color(Color(hex: 0x160E31)))
    }

    /// The path is not mirrored in the lake, because text stands there.
    private func drawPath(_ context: GraphicsContext, _ w: Double, _ h: Double) {
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * w, y: y * h) }
        let path = Self.smooth([(0.1, 0.965), (0.27, 0.95), (0.43, 0.925), (0.5, 0.885), (0.42, 0.84), (0.47, 0.79), (0.59, 0.765), (0.62, 0.72), (0.56, 0.685), (0.6, 0.63), (0.655, 0.575), (0.69, 0.503)].map(point))
        let reached = max(min(Double(day.total) / Double(day.goal), 1), 0.001)
        context.stroke(path.trimmedPath(from: reached, to: 1), with: .color(.white.opacity(0.9)), style: .init(lineWidth: 2.5, lineCap: .round, dash: [0.1, 6.5]))
        context.stroke(path.trimmedPath(from: 0, to: reached), with: .color(.white), style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round))
        func dot(_ center: CGPoint, _ r: Double, _ color: Color) {
            context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
        }
        var total = 0
        for drink in day.drinks.dropLast() {
            total += drink.milliliters
            if let camp = path.trimmedPath(from: 0, to: min(Double(total) / Double(day.goal), 1)).currentPoint { dot(camp, 6.5, .white); dot(camp, 3.5, Color(hex: 0x8A4079)) }
        }
        if let here = path.trimmedPath(from: 0, to: reached).currentPoint {
            dot(here, 20, Color(hex: 0xFFD18A).opacity(0.35)); dot(here, 12, .white); dot(here, 8, Color(hex: 0xFF8A3D))
        }
        let top = point(0.69, 0.5)
        context.stroke(Path { $0.move(to: top); $0.addLine(to: CGPoint(x: top.x, y: top.y - 30)) }, with: .color(.white), style: .init(lineWidth: 2.5, lineCap: .round))
        context.fill(Path { $0.addLines([CGPoint(x: top.x, y: top.y - 30), CGPoint(x: top.x + 22, y: top.y - 23), CGPoint(x: top.x, y: top.y - 15)]) }, with: .color(Color(hex: 0xFF8A3D)))
    }

    /// A curve through all points (Catmull-Rom).
    private static func smooth(_ points: [CGPoint]) -> Path {
        Path { path in
            path.move(to: points[0])
            for n in 0..<points.count - 1 {
                let a = points[max(n - 1, 0)], b = points[n], c = points[n + 1], d = points[min(n + 2, points.count - 1)]
                path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                              control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
            }
        }
    }
}
#endif
