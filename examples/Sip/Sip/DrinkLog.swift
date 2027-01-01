import Observation
import SwiftUI

struct Drink: Identifiable {
    let id = UUID()
    let name: String
    let milliliters: Int
    /// Hour of the day, 13.5 is half past one.
    let hour: Double
}

/// Everything a screen shows. All levels get the same value.
struct Day {
    var drinks: [Drink]
    let goal = 2_400
    let now = 16.5
    let title = "Friday"
    /// Liters of the last seven days, today last.
    let pastWeek = [2.1, 2.4, 1.6, 2.5, 2.4, 2.6]
    let streak = 3

    var total: Int { drinks.reduce(0) { $0 + $1.milliliters } }
    var left: Int { max(0, goal - total) }
    var fraction: Double { min(1, Double(total) / Double(goal)) }
    var week: [Double] { pastWeek + [Double(total) / 1_000] }
    static let weekdays = ["Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri"]

    /// Sample data with a fixed time, so screenshots stay comparable.
    static let sample = Day(drinks: [
        Drink(name: "Water", milliliters: 400, hour: 7.6),
        Drink(name: "Green tea", milliliters: 250, hour: 10.2),
        Drink(name: "Water", milliliters: 500, hour: 12.8),
        Drink(name: "Sparkling water", milliliters: 330, hour: 15.4),
    ])

    /// The sample drinks, scaled so that they add up to this share of the goal.
    static func sample(percent: Double) -> Day {
        guard percent > 0 else { return Day(drinks: []) }
        let target = Int(percent / 100 * Double(sample.goal))
        var poured = 0, before = 0
        return Day(drinks: sample.drinks.map { drink in
            before += drink.milliliters
            let amount = target * before / sample.total - poured
            poured += amount
            return Drink(name: drink.name, milliliters: amount, hour: drink.hour)
        })
    }
}

@MainActor @Observable
final class DrinkLog {
    private(set) var day: Day

    init(day: Day) {
        self.day = day
    }

    func add() {
        day.drinks.append(Drink(name: "Water", milliliters: 250, hour: day.now))
    }
}

extension Int {
    var grouped: String { formatted(.number.locale(Locale(identifier: "en_US"))) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    /// `@Sendable`, because SwiftUI may ask for the color off the main thread while it animates.
    nonisolated init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { @Sendable traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}

/// Scattered but always the same value from 0 to 1, so bubbles and stars look random and stay put.
nonisolated func scatter(_ n: Int, _ row: Double = 0) -> Double {
    let value = sin(Double(n) * 12.9898 + row * 78.233) * 43_758.5453
    return value - value.rounded(.down)
}

func clock(_ hour: Double) -> String {
    let minutes = Int((hour * 60).rounded())
    return "\(minutes / 60):" + (minutes % 60 < 10 ? "0" : "") + "\(minutes % 60)"
}
