#if DEBUG
import SwiftUI

/// Level 3: the day is the hero. The sky has the light of the current hour, the line is what you drank.
struct BoldScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let surface = Color(light: 0xFFFFFF, dark: 0x12191C)
    private let ink = Color(light: 0x10242B, dark: 0xEDF3F4)
    private let quiet = Color(light: 0x5B6C72, dark: 0x96A7AD)
    private let deep = Color(light: 0x0F3547, dark: 0x081A24)
    private let middle = Color(light: 0x2B6474, dark: 0x143C49)
    private let glow = Color(light: 0xE09A5B, dark: 0x8A5A3A)
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 84
    @ScaledMetric private var column: CGFloat = 300

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                drinks
            }
        }
        .foregroundStyle(ink)
        .background { VStack(spacing: 0) { deep; surface }.ignoresSafeArea() }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(day.title).font(.body.weight(.medium)).padding(.top, 16)
            Text(day.left.grouped).font(.system(size: figure, weight: .bold)).tracking(-3).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5).padding(.top, 8)
            Text(day.left > 0 ? "milliliters before the sun is down" : "milliliters left. You beat the sunset").font(.title3.weight(.medium))
            DrinkPath(day: day).frame(height: 210).padding(.top, 24).dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.bottom, 104)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(stops: [.init(color: deep, location: 0), .init(color: middle, location: 0.72), .init(color: glow, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .horizontal) // iPhone Duo keeps its status bar at the side
        }
    }

    private var drinks: some View {
        VStack(alignment: .leading, spacing: 18) {
            if day.drinks.isEmpty { Text("Nothing yet. Your line starts with the first glass.").foregroundStyle(quiet) }
            // A second column on wide displays, so a name and its number stay close together.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: column), spacing: 56)], spacing: 18) {
                ForEach(day.drinks.reversed()) { drink in
                    HStack {
                        Text(drink.name).font(.headline)
                        Text(clock(drink.hour)).font(.subheadline).monospacedDigit().foregroundStyle(quiet)
                        Spacer()
                        Text("\(drink.milliliters) ml").monospacedDigit().foregroundStyle(quiet)
                    }
                }
            }
            Text("Goal reached \(day.streak) days in a row").font(.subheadline).foregroundStyle(quiet)
        }
        .padding(.horizontal, 24)
        .padding(.top, 64)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32).fill(surface).ignoresSafeArea(edges: .horizontal)
        }
        .overlay(alignment: .top) {
            Button(action: addDrink) {
                Image(systemName: "plus").font(.title.weight(.semibold)).foregroundStyle(deep)
                    .frame(width: 80, height: 80).background(Color(hex: 0xFFC98C), in: .circle)
                    .overlay { Circle().strokeBorder(surface, lineWidth: 5) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a glass, 250 milliliters")
            .offset(y: -40)
        }
        .padding(.top, -40)
    }
}

private struct DrinkPath: View {
    let day: Day

    var body: some View {
        Canvas { context, size in
            let base = size.height - 26
            func x(_ hour: Double) -> Double { size.width * (hour - 6) / 16 }
            func y(_ amount: Int) -> Double { base - (base - 24) * min(Double(amount) / Double(day.goal), 1.05) }
            func ease(_ path: inout Path, _ from: CGPoint, _ to: CGPoint) {
                let middle = (from.x + to.x) / 2
                path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
            }
            var total = 0
            var last = CGPoint(x: x(6), y: base)
            var stops: [CGPoint] = []
            var path = Path()
            path.move(to: last)
            for drink in day.drinks {
                total += drink.milliliters
                let next = CGPoint(x: x(drink.hour), y: y(total))
                ease(&path, last, next)
                stops.append(next)
                last = next
            }
            let now = CGPoint(x: x(day.now), y: y(total))
            path.addLine(to: now)
            var area = path
            area.addLine(to: CGPoint(x: now.x, y: base))
            area.addLine(to: CGPoint(x: x(6), y: base))
            context.fill(area, with: .linearGradient(Gradient(colors: [.white.opacity(0.28), .white.opacity(0.02)]),
                                                     startPoint: CGPoint(x: 0, y: now.y), endPoint: CGPoint(x: 0, y: base)))
            context.stroke(path, with: .color(.white), style: .init(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            var rest = Path()
            rest.move(to: now)
            ease(&rest, now, CGPoint(x: x(22) - 4, y: y(day.goal)))
            context.stroke(rest, with: .color(.white.opacity(0.75)), style: .init(lineWidth: 2.5, lineCap: .round, dash: [0.1, 7]))
            func dot(_ center: CGPoint, _ radius: Double, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
            }
            for stop in stops { dot(stop, 5, .white) }
            dot(now, 13, .white.opacity(0.3))
            dot(now, 8, Color(hex: 0xFFD9A3))
            for hour in [6, 10, 14, 18, 22] {
                context.draw(Text("\(hour)").font(.caption.weight(.medium)).foregroundStyle(.white),
                             at: CGPoint(x: min(max(x(Double(hour)), 5), size.width - 9), y: size.height - 7))
            }
        }
        .accessibilityLabel("\(day.total.grouped) of \(day.goal.grouped) milliliters so far")
    }
}
#endif
