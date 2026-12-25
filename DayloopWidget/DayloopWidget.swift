import SwiftUI
import WidgetKit

// MARK: - Timeline

struct DayloopEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot
}

struct DayloopTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> DayloopEntry {
        DayloopEntry(
            date: Date(),
            snapshot: WidgetSnapshot(
                streakDays: 4,
                bestStreak: 9,
                trackerItems: [
                    .init(id: "1", title: "DSA", isDone: false),
                    .init(id: "2", title: "Read 10 pages", isDone: true)
                ],
                todoItems: [],
                updatedAt: Date()
            )
        )
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (DayloopEntry) -> Void
    ) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(DayloopEntry(date: Date(), snapshot: .load()))
        }
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<DayloopEntry>) -> Void
    ) {
        let calendar = Calendar.current
        let snapshot = WidgetSnapshot.load()
        let now = Date()
        var entries = [DayloopEntry(date: now, snapshot: snapshot)]

        // One entry at each coming midnight so the reverse year countdown
        // and the today list roll over on their own, even if the app is
        // never opened. The app also reloads timelines on every change.
        var day = calendar.startOfDay(for: now)
        for _ in 0..<7 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
                break
            }
            entries.append(DayloopEntry(date: next, snapshot: snapshot))
            day = next
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Palette (matches the app notebook identity)

private extension Color {
    static let widgetPaper = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.090, green: 0.078, blue: 0.063, alpha: 1)
                : UIColor(red: 0.980, green: 0.965, blue: 0.933, alpha: 1)
        }
    )
    static let widgetInk = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.949, green: 0.922, blue: 0.867, alpha: 1)
                : UIColor(red: 0.129, green: 0.114, blue: 0.086, alpha: 1)
        }
    )
    static let widgetInkSecondary = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.663, green: 0.620, blue: 0.541, alpha: 1)
                : UIColor(red: 0.431, green: 0.392, blue: 0.333, alpha: 1)
        }
    )
    static let widgetHairline = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.200, green: 0.173, blue: 0.133, alpha: 1)
                : UIColor(red: 0.890, green: 0.851, blue: 0.784, alpha: 1)
        }
    )
    static let widgetEmber = Color(red: 0.851, green: 0.310, blue: 0.149)
    static let widgetDone = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.369, green: 0.608, blue: 0.510, alpha: 1)
                : UIColor(red: 0.180, green: 0.353, blue: 0.298, alpha: 1)
        }
    )
}

// MARK: - 3D flame
//
// Layered, perfectly symmetrical flame silhouettes: a deep ember outer
// flame with a soft glow and drop shadow for depth, an orange mid flame, a
// bright amber inner flame, and a small pale core with a centred highlight.
// Every layer shares the same mirrored teardrop path with two symmetric
// side flicks, so the flame reads as one proper, balanced flame. When the
// streak is zero the flame goes quiet grey, like an unlit wick.

struct FlameShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * w, y: rect.minY + y * h)
        }
        var path = Path()
        // Symmetrical teardrop flame. Every point and control point on the
        // right is mirrored exactly on the left (x becomes 1 - x), giving a
        // balanced silhouette: centre tip, two matching side flicks, gentle
        // notches below them, and a round, even base.
        path.move(to: point(0.50, 0.00))
        // Right shoulder sweeping out to the right flick tip.
        path.addCurve(
            to: point(0.76, 0.42),
            control1: point(0.53, 0.15),
            control2: point(0.66, 0.23)
        )
        // Right flick curling back in to the notch.
        path.addCurve(
            to: point(0.72, 0.58),
            control1: point(0.74, 0.49),
            control2: point(0.72, 0.53)
        )
        // Right belly swelling out, then rounding into the base.
        path.addCurve(
            to: point(0.76, 0.82),
            control1: point(0.79, 0.69),
            control2: point(0.79, 0.76)
        )
        path.addCurve(
            to: point(0.50, 1.00),
            control1: point(0.68, 0.97),
            control2: point(0.60, 1.00)
        )
        // Left base, mirrored.
        path.addCurve(
            to: point(0.24, 0.82),
            control1: point(0.41, 1.00),
            control2: point(0.32, 0.97)
        )
        // Left belly, mirrored.
        path.addCurve(
            to: point(0.28, 0.58),
            control1: point(0.21, 0.76),
            control2: point(0.21, 0.69)
        )
        // Left notch out to the left flick tip, mirrored.
        path.addCurve(
            to: point(0.24, 0.42),
            control1: point(0.28, 0.53),
            control2: point(0.26, 0.49)
        )
        // Left shoulder back up to the centre tip, mirrored.
        path.addCurve(
            to: point(0.50, 0.00),
            control1: point(0.34, 0.23),
            control2: point(0.47, 0.15)
        )
        path.closeSubpath()
        return path
    }
}

struct DayloopFlame: View {
    var isLit: Bool
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            if isLit {
                // Warm glow behind the flame.
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.widgetEmber.opacity(0.38),
                                Color.widgetEmber.opacity(0.0)
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: size * 0.72
                        )
                    )
                    .frame(width: size * 1.45, height: size * 1.45)
                    .offset(y: size * 0.06)
            }

            // Outer flame.
            FlameShape()
                .fill(
                    LinearGradient(
                        colors: isLit
                            ? [
                                Color(red: 0.851, green: 0.310, blue: 0.149),
                                Color(red: 0.788, green: 0.208, blue: 0.086)
                            ]
                            : [
                                Color.widgetInkSecondary.opacity(0.45),
                                Color.widgetInkSecondary.opacity(0.30)
                            ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.78, height: size)
                .shadow(
                    color: isLit
                        ? Color.widgetEmber.opacity(0.45)
                        : Color.black.opacity(0.12),
                    radius: size * 0.10,
                    x: 0,
                    y: size * 0.05
                )

            // Mid flame, centred on the same axis for symmetry.
            FlameShape()
                .fill(
                    LinearGradient(
                        colors: isLit
                            ? [
                                Color(red: 0.949, green: 0.537, blue: 0.180),
                                Color(red: 0.910, green: 0.384, blue: 0.110)
                            ]
                            : [
                                Color.widgetInkSecondary.opacity(0.30),
                                Color.widgetInkSecondary.opacity(0.20)
                            ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.54, height: size * 0.72)
                .offset(y: size * 0.13)

            // Inner flame.
            FlameShape()
                .fill(
                    LinearGradient(
                        colors: isLit
                            ? [
                                Color(red: 1.000, green: 0.812, blue: 0.306),
                                Color(red: 0.973, green: 0.624, blue: 0.161)
                            ]
                            : [
                                Color.widgetInkSecondary.opacity(0.22),
                                Color.widgetInkSecondary.opacity(0.14)
                            ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.34, height: size * 0.48)
                .offset(y: size * 0.24)

            // Pale core.
            FlameShape()
                .fill(
                    isLit
                        ? Color(red: 1.000, green: 0.937, blue: 0.741)
                        : Color.widgetInkSecondary.opacity(0.16)
                )
                .frame(width: size * 0.17, height: size * 0.27)
                .offset(y: size * 0.345)

            if isLit {
                // Centred specular sheen down the flame's axis, keeping the
                // silhouette balanced while giving it a glossy 3D feel.
                Ellipse()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: size * 0.09, height: size * 0.30)
                    .offset(y: -size * 0.14)
                    .blur(radius: size * 0.035)
            }
        }
        .frame(width: size * 1.1, height: size * 1.12)
        .accessibilityHidden(true)
    }
}

// MARK: - Streak block (the sketch: flame, X Days, reverse countdown)

struct StreakBlock: View {
    var entry: DayloopEntry
    var flameSize: CGFloat = 58
    var numberSize: CGFloat = 30

    private var streak: Int { entry.snapshot.streakDays }

    var body: some View {
        VStack(spacing: 2) {
            DayloopFlame(isLit: streak > 0, size: flameSize)

            Text("\(streak) \(streak == 1 ? "Day" : "Days")")
                .font(.system(size: numberSize, weight: .semibold, design: .serif))
                .monospacedDigit()
                .foregroundStyle(Color.widgetInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(YearCountdown.label(on: entry.date))
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Color.widgetInkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(streak) day streak. \(YearCountdown.label(on: entry.date))."
        )
    }
}

// MARK: - Today list (longer widgets)

struct TodayList: View {
    var entry: DayloopEntry
    var maxRows: Int

    private var items: [WidgetSnapshot.Item] {
        Array(entry.snapshot.todayItems.prefix(maxRows))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.snapshot.showsTrackerItems ? "Tracker today" : "Today")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.widgetInkSecondary)
                .padding(.bottom, 8)

            if items.isEmpty {
                Spacer(minLength: 0)
                Text("Add something to get started")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.widgetInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Your streak starts with one small day.")
                    .font(.caption)
                    .foregroundStyle(Color.widgetInkSecondary)
                    .padding(.top, 3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else {
                ForEach(items) { item in
                    HStack(spacing: 9) {
                        ZStack {
                            Circle()
                                .fill(item.isDone ? Color.widgetDone : Color.clear)
                            Circle()
                                .strokeBorder(
                                    item.isDone
                                        ? Color.clear
                                        : Color.widgetInk.opacity(0.35),
                                    lineWidth: 1.4
                                )
                            if item.isDone {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(width: 18, height: 18)

                        Text(item.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(
                                item.isDone
                                    ? Color.widgetInkSecondary
                                    : Color.widgetInk
                            )
                            .strikethrough(item.isDone, color: Color.widgetInkSecondary)
                            .lineLimit(1)

                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 5)

                    if item.id != items.last?.id {
                        Divider()
                            .overlay(Color.widgetHairline)
                            .padding(.leading, 27)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Widget views by family

struct DayloopWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: DayloopEntry

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                HStack(spacing: 18) {
                    StreakBlock(entry: entry, flameSize: 52, numberSize: 26)
                        .frame(width: 118)
                    Divider().overlay(Color.widgetHairline)
                    TodayList(entry: entry, maxRows: 3)
                }
            case .systemLarge:
                VStack(spacing: 14) {
                    HStack(spacing: 16) {
                        DayloopFlame(
                            isLit: entry.snapshot.streakDays > 0,
                            size: 54
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(
                                "\(entry.snapshot.streakDays) \(entry.snapshot.streakDays == 1 ? "Day" : "Days")"
                            )
                            .font(.system(size: 30, weight: .semibold, design: .serif))
                            .monospacedDigit()
                            .foregroundStyle(Color.widgetInk)
                            Text(YearCountdown.label(on: entry.date))
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Color.widgetInkSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    Divider().overlay(Color.widgetHairline)
                    TodayList(entry: entry, maxRows: 6)
                }
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        DayloopFlame(
                            isLit: entry.snapshot.streakDays > 0,
                            size: 18
                        )
                        Text("\(entry.snapshot.streakDays)")
                            .font(.headline.weight(.bold))
                            .monospacedDigit()
                    }
                }
            case .accessoryRectangular:
                HStack(spacing: 8) {
                    DayloopFlame(
                        isLit: entry.snapshot.streakDays > 0,
                        size: 30
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(entry.snapshot.streakDays) day streak")
                            .font(.headline)
                            .monospacedDigit()
                        Text(YearCountdown.label(on: entry.date))
                            .font(.caption)
                            .monospacedDigit()
                    }
                    Spacer(minLength: 0)
                }
            default: // systemSmall and anything new
                StreakBlock(entry: entry)
            }
        }
        .containerBackground(Color.widgetPaper, for: .widget)
        .widgetURL(URL(string: "dayloop://tracker"))
    }
}

struct DayloopStreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "DayloopStreakWidget",
            provider: DayloopTimelineProvider()
        ) { entry in
            DayloopWidgetView(entry: entry)
        }
        .configurationDisplayName("Dayloop Streak")
        .description("Your streak flame, days, and the reverse countdown to year end.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

@main
struct DayloopWidgetBundle: WidgetBundle {
    var body: some Widget {
        DayloopStreakWidget()
    }
}
