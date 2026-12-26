import SwiftUI

/// Level 2, the chosen style: one surface, type and space do the work, each drink is a segment of the day.
struct ProScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let paper = Color(light: 0xFFFFFF, dark: 0x0E1112)
    private let ink = Color(light: 0x121617, dark: 0xF0F3F4)
    private let quiet = Color(light: 0x5F696D, dark: 0x98A3A7)
    private let line = Color(light: 0xE2E7E9, dark: 0x262C2E)
    private let accent = Color(light: 0x0B6E8A, dark: 0x55BBD6)
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 76
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        ScrollView {
            // Two columns when there is room, so a name and its number stay close together.
            let columns = width == .regular && !typeSize.isAccessibilitySize
            let layout = columns ? AnyLayout(HStackLayout(alignment: .top, spacing: 56)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    today
                    if columns { weekSection }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) {
                    if !columns { rule.padding(.top, 32) }
                    drinks
                    if !columns { weekSection }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .foregroundStyle(ink)
        .background(paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button(action: addDrink) {
                Text("Add a glass, 250 ml").font(.body.weight(.semibold)).foregroundStyle(paper)
                    .frame(maxWidth: .infinity, minHeight: 56).background(ink, in: .capsule)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 480)
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(paper)
        }
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(day.title).font(.body.weight(.medium)).foregroundStyle(quiet).padding(.top, 16)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(day.left.grouped).font(.system(size: figure, weight: .semibold)).tracking(-3).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text("ml left").font(.title3).foregroundStyle(quiet)
            }
            .padding(.top, 12)
            .accessibilityElement(children: .combine)
            budget.padding(.top, 8)
        }
    }

    private var drinks: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("Drinks")
            if day.drinks.isEmpty {
                Text("Nothing yet. Start with a glass of water.").foregroundStyle(quiet).padding(.vertical, 10)
            }
            ForEach(day.drinks.reversed()) { row($0) }
        }
    }

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            rule.padding(.top, 20)
            heading("Week")
            week
        }
    }

    private var rule: some View { Rectangle().fill(line).frame(height: 1) }

    private func heading(_ title: String) -> some View {
        Text(title).font(.title3.weight(.semibold)).padding(.top, 24).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
    }

    private var budget: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                let room = proxy.size.width - Double(day.drinks.count) * 3
                let scale = max(day.goal, day.total)
                HStack(spacing: 3) {
                    ForEach(day.drinks) { drink in
                        RoundedRectangle(cornerRadius: 3).fill(accent).frame(width: max(2, room * Double(drink.milliliters) / Double(scale)))
                    }
                    RoundedRectangle(cornerRadius: 3).fill(line)
                }
            }
            .frame(height: 16)
            Text("\(day.total.grouped) of \(day.goal.grouped) ml").font(.subheadline).monospacedDigit().foregroundStyle(quiet)
        }
    }

    private func row(_ drink: Drink) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(drink.name).font(.body.weight(.medium))
                Text(clock(drink.hour)).font(.footnote).foregroundStyle(quiet)
            }
            Spacer()
            Text("\(drink.milliliters) ml").font(.body.weight(.semibold))
        }
        .monospacedDigit()
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Goal reached \(day.streak) days in a row").font(.subheadline).foregroundStyle(quiet)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(zip(Day.weekdays, day.week).enumerated()), id: \.offset) { index, item in
                    VStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3).fill(index == 6 ? accent : quiet.opacity(0.35)).frame(height: 4 + 22 * item.1)
                        if !typeSize.isAccessibilitySize { Text(item.0).font(.footnote).foregroundStyle(quiet) }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Liters per day for the last seven days")
        }
    }
}
