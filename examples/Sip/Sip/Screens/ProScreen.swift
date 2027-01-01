import SwiftUI

/// Level 2, the chosen style: the day is one glass, and every drink is a layer in its own color.
struct ProScreen: View {
    let day: Day
    let addDrink: () -> Void

    private let paper = Color(light: 0xF5F1E8, dark: 0x101514)
    private let ink = Color(light: 0x15211F, dark: 0xF2EFE6)
    private let quiet = Color(light: 0x5C6763, dark: 0x9DA8A3)
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 104
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        ScrollView {
            // Two columns when there is room, so the glass keeps its size.
            let columns = width == .regular && !typeSize.isAccessibilitySize
            let layout = columns ? AnyLayout(HStackLayout(alignment: .top, spacing: 56)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    today
                    if columns { week.padding(.top, 48) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 0) {
                    DayGlass(day: day, ink: ink, quiet: quiet, height: columns ? 480 : 372).padding(.top, columns ? 20 : 12)
                    if !columns { week.padding(.top, 32) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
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
            Text(day.title).font(.body.weight(.medium)).foregroundStyle(quiet).padding(.top, 12)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(day.left.grouped).font(.system(size: figure, weight: .medium)).tracking(-5).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5).padding(.trailing, 5)
                Text("ml to go").font(.title3).foregroundStyle(quiet)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var week: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Goal reached \(day.streak) days in a row").font(.subheadline).foregroundStyle(quiet)
            HStack(spacing: 0) {
                ForEach(Array(zip(Day.weekdays, day.week).enumerated()), id: \.offset) { index, item in
                    VStack(spacing: 8) {
                        MiniGlass(share: item.1 * 1_000 / Double(day.goal), isToday: index == 6, outline: quiet).frame(width: 26, height: 34)
                        if !typeSize.isAccessibilitySize {
                            Text(item.0).font(.footnote.weight(index == 6 ? .semibold : .regular)).foregroundStyle(index == 6 ? ink : quiet)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("How full each of the last seven days was")
        }
    }
}
