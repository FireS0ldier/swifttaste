#if DEBUG
import SwiftUI

/// Level 1: plain iOS, done carefully.
struct BasicScreen: View {
    let day: Day
    let addDrink: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Left today").font(.subheadline).foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(day.left.grouped).font(.largeTitle.bold()).monospacedDigit()
                            Text("ml").font(.title3).foregroundStyle(.secondary)
                        }
                        ProgressView(value: day.fraction)
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                    Button("Add a glass, 250 ml", action: addDrink).fontWeight(.semibold)
                }
                Section("Drinks") {
                    if day.drinks.isEmpty { Text("Nothing yet. Start with a glass of water.").foregroundStyle(.secondary) }
                    ForEach(day.drinks.reversed()) { drink in
                        LabeledContent {
                            Text("\(drink.milliliters) ml").monospacedDigit()
                        } label: {
                            Text(drink.name)
                            Text(clock(drink.hour))
                        }
                    }
                }
                Section("This week") {
                    LabeledContent("Goal reached", value: "\(day.streak) days in a row")
                    LabeledContent("Daily average", value: average)
                }
            }
            .navigationTitle(day.title)
        }
    }

    private var average: String {
        let liters = day.pastWeek.reduce(0, +) / Double(day.pastWeek.count)
        return liters.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US"))) + " l"
    }
}
#endif
