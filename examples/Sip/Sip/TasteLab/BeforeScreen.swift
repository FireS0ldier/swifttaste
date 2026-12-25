#if DEBUG
import SwiftUI

/// The generic look on purpose. `taste.py check` should complain about this file.
struct BeforeScreen: View {
    let day: Day
    let addDrink: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Stay hydrated! 💧").font(.headline)
                        Text("\(day.total.grouped) / \(day.goal.grouped) ml").font(.title.bold())
                        ProgressView(value: day.fraction).tint(.white)
                    }
                    .foregroundStyle(.white)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
                    HStack(spacing: 12) {
                        tile("target", "\(Int(day.fraction * 100))%", "Goal", .green)
                        tile("flame.fill", "\(day.streak)", "Streak", .orange)
                        tile("cup.and.saucer.fill", "\(day.drinks.count)", "Drinks", .pink)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Today's Drinks", systemImage: "list.bullet").font(.headline)
                        ForEach(day.drinks) { drink in
                            HStack {
                                Image(systemName: "drop.fill").foregroundStyle(.blue)
                                Text(drink.name)
                                Spacer()
                                Text("\(drink.milliliters) ml").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Weekly Overview", systemImage: "chart.bar.fill").font(.headline)
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach(Array(day.week.enumerated()), id: \.offset) { _, liters in
                                RoundedRectangle(cornerRadius: 6).fill(Color.purple.gradient).frame(height: 8 + 28 * liters)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .toolbar { Button(action: addDrink) { Image(systemName: "plus.circle.fill").foregroundStyle(.purple) } }
        }
    }

    private func tile(_ symbol: String, _ value: String, _ title: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color)
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
#endif
