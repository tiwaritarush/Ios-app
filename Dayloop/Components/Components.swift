import SwiftUI
import UIKit

// MARK: - Theme
//
// Dayloop is a warm paper notebook: paper background, ink text, hairlines
// instead of boxy cards, and one accent (ember) reserved for action,
// selection, today, and the streak. Deep green means done. Every color has
// a deliberate dark-mode value; dark is the same notebook at night, not an
// inverted afterthought.

extension Color {
    /// Page background. Light #FAF6EE, dark #171410.
    static let paper = Color.dynamic(light: (0.980, 0.965, 0.933), dark: (0.090, 0.078, 0.063))
    /// Primary text. Light #211D16, dark #F2EBDD.
    static let ink = Color.dynamic(light: (0.129, 0.114, 0.086), dark: (0.949, 0.922, 0.867))
    /// Secondary text. Light #6E6455, dark #A99E8A. Both clear 4.5:1 on paper.
    static let inkSecondary = Color.dynamic(light: (0.431, 0.392, 0.333), dark: (0.663, 0.620, 0.541))
    /// Separators and quiet borders. Light #E3D9C8, dark #332C22.
    static let hairline = Color.dynamic(light: (0.890, 0.851, 0.784), dark: (0.200, 0.173, 0.133))
    /// Raised surface, used sparingly. Light #FFFDF8, dark #201B15.
    static let surface = Color.dynamic(light: (1.000, 0.992, 0.973), dark: (0.125, 0.106, 0.082))
    /// The one accent: streak, today, selection, primary add. #D94F26.
    static let ember = Color(red: 0.851, green: 0.310, blue: 0.149)
    /// Completed / done. Light #2E5A4C, lifted in dark so it stays legible.
    static let doneGreen = Color.dynamic(light: (0.180, 0.353, 0.298), dark: (0.369, 0.608, 0.510))

    private static func dynamic(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double)
    ) -> Color {
        Color(uiColor: UIColor { traitCollection in
            let value = traitCollection.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: value.red, green: value.green, blue: value.blue, alpha: 1)
        })
    }
}

extension Font {
    /// Serif display type for greetings, plan titles, and the streak number.
    /// UI and body text stay in the default sans.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        Font.system(style, design: .serif).weight(weight)
    }
}

/// Paper page with a faint dot grid, like a notebook. Barely visible on
/// purpose: texture, not decoration.
struct DayloopBackground: View {
    var body: some View {
        ZStack {
            Color.paper
            Canvas { context, size in
                let spacing: CGFloat = 26
                let radius: CGFloat = 1.1
                var x = spacing
                while x < size.width {
                    var y = spacing
                    while y < size.height {
                        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(Color.hairline.opacity(0.55)))
                        y += spacing
                    }
                    x += spacing
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The Dayloop mark: an ink loop ring with a gap at the top right and an
/// ember check inside, drawn to match the app icon. Used small, next to the
/// Today and Tracker headers. No container, no badge, just the mark.
struct DayloopLogoMark: View {
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.07, to: 0.93)
                .stroke(
                    Color.ink,
                    style: StrokeStyle(lineWidth: size * 0.13, lineCap: .round)
                )
                .rotationEffect(.degrees(-52))
                .padding(size * 0.07)

            Path { path in
                path.move(to: CGPoint(x: size * 0.36, y: size * 0.53))
                path.addLine(to: CGPoint(x: size * 0.47, y: size * 0.64))
                path.addLine(to: CGPoint(x: size * 0.66, y: size * 0.38))
            }
            .stroke(
                Color.ember,
                style: StrokeStyle(
                    lineWidth: size * 0.11,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Thin progress line. Replaces the old progress ring: progress supports the
/// content, it is not the content.
struct ProgressBar: View {
    var progress: Double
    var color: Color = .ember
    var height: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.hairline)
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * CGFloat(max(0, min(1, progress))))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.22), value: progress)
        .accessibilityHidden(true)
    }
}

/// Circular checkbox: an ink ring that fills flat when checked, with a white
/// check. The fill color carries the meaning (green for done todos, the plan
/// color for tracker days).
struct FillCheckbox: View {
    var isChecked: Bool
    var color: Color
    var size: CGFloat = 34
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isChecked ? color : Color.surface)
                Circle()
                    .strokeBorder(isChecked ? Color.clear : Color.ink.opacity(0.35), lineWidth: 1.5)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(isChecked ? 1 : 0.4)
                    .opacity(isChecked ? 1 : 0)
            }
            .frame(width: size, height: size)
            .animation(.spring(response: 0.32, dampingFraction: 0.7), value: isChecked)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(isChecked ? "Completed" : "Not completed")
        .accessibilityHint(isChecked ? "Double tap to undo" : "Double tap to complete")
    }
}

/// Streak flame and count in a quiet hairline capsule. Ember is the streak
/// color; the number stays ink.
struct StreakFlameBadge: View {
    var streak: Int
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "flame.fill")
                .font(compact ? .caption : .subheadline)
                .foregroundStyle(streak > 0 ? Color.ember : Color.inkSecondary)
            Text("\(streak)")
                .font(compact ? .subheadline.weight(.semibold) : .headline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 5 : 7)
        .background(Color.surface, in: Capsule())
        .overlay {
            Capsule().strokeBorder(Color.hairline, lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak) day streak")
    }
}

/// Seven dots for the last seven days, filled ember when anything was
/// completed that day. Today gets an ember ring until it is done.
struct WeekDots: View {
    var completedDates: [Date]

    private var lastSevenDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return (0..<7).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: today)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(lastSevenDays, id: \.self) { day in
                let done = completedDates.contains { Calendar.current.isDate($0, inSameDayAs: day) }
                let isToday = Calendar.current.isDateInToday(day)
                VStack(spacing: 6) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption2.weight(isToday ? .bold : .medium))
                        .foregroundStyle(isToday ? Color.ember : Color.inkSecondary)
                    ZStack {
                        Circle()
                            .fill(done ? Color.ember : Color.surface)
                        Circle()
                            .strokeBorder(
                                isToday && !done ? Color.ember : Color.hairline,
                                lineWidth: isToday && !done ? 1.5 : 1
                            )
                        if done {
                            Image(systemName: "checkmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 24, height: 24)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last seven days activity")
    }
}

/// Quiet meta text: a small colored icon and secondary label, no pill.
struct Chip: View {
    var icon: String
    var text: String
    var color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.inkSecondary)
        }
    }
}

/// Small-caps section header with a count, in secondary ink.
struct DayloopSectionHeader: View {
    var title: String
    var count: Int? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.inkSecondary)
            Spacer()
            if let count {
                Text("\(count)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Teaching empty state: a plain symbol in a hairline circle, a serif
/// headline, one sentence on what to do, and one clear action.
struct PaperEmptyState: View {
    var icon: String
    var title: String
    var message: String
    var buttonTitle: String
    var filledButton: Bool = false
    var action: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3.weight(.medium))
                .foregroundStyle(Color.inkSecondary)
                .frame(width: 56, height: 56)
                .overlay {
                    Circle().strokeBorder(Color.hairline, lineWidth: 1)
                }
                .accessibilityHidden(true)

            Text(title)
                .font(.serif(.title3))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: action) {
                Text(buttonTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(filledButton ? Color.white : Color.ember)
                    .padding(.horizontal, filledButton ? 20 : 8)
                    .frame(minHeight: 44)
                    .background(
                        filledButton ? Color.ember : Color.clear,
                        in: Capsule()
                    )
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
    }
}

/// Primary add control: an ember Liquid Glass circle with a white plus.
/// Glass stays on controls, never on content.
struct AddCircleButton: View {
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.ember).interactive(), in: .circle)
        .shadow(color: Color.ink.opacity(0.18), radius: 14, y: 6)
        .accessibilityLabel(label)
    }
}

/// Lightweight confetti made of SwiftUI shapes, in the notebook palette.
/// Deterministic piece layout so it never needs random state, and it
/// respects Reduce Motion.
struct ConfettiView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate = false

    private let colors: [Color] = [
        .ember,
        Color(red: 0.788, green: 0.561, blue: 0.208), // ochre
        Color(red: 0.498, green: 0.612, blue: 0.478), // sage
        Color(red: 0.706, green: 0.396, blue: 0.353), // clay
        .doneGreen
    ]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(0..<42, id: \.self) { index in
                    let x = proxy.size.width * CGFloat((index * 37) % 100) / 100
                    let delay = Double(index % 9) * 0.05
                    let size = CGFloat(7 + (index % 4) * 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(colors[index % colors.count])
                        .frame(width: size, height: size * 1.7)
                        .rotationEffect(.degrees(animate ? Double((index * 53) % 360) : 0))
                        .position(
                            x: x,
                            y: animate ? proxy.size.height + 40 : -40
                        )
                        .animation(
                            reduceMotion ? nil : .easeIn(duration: 1.7).delay(delay),
                            value: animate
                        )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            if !reduceMotion { animate = true }
        }
    }
}

extension View {
    /// Quiet raised surface: warm white, hairline border, soft offset shadow.
    /// Most content sits directly on the paper; use this sparingly.
    func dayloopCard(cornerRadius: CGFloat = 18) -> some View {
        self
            .background(Color.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            }
            .shadow(color: Color.ink.opacity(0.06), radius: 12, y: 4)
    }
}

/// Floating streak chip: regular Liquid Glass, untinted, flame carries the
/// colour. Only for surfaces that truly float over scrolling content.
struct GlassStreakChip: View {
    var streak: Int
    var freezes: Int = 0

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(streak > 0 ? Color.ember : Color.inkSecondary)
            Text("\(streak)")
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText())
            if freezes > 0 {
                Image(systemName: "snowflake")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.inkSecondary)
                Text("\(freezes)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak) day streak, \(freezes) freezes left")
    }
}

/// Small glass Undo toast, shown above the bottom chrome after completing,
/// deleting, or rescheduling. Every destructive swipe gets one.
struct UndoToast: View {
    var message: String
    var undo: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Button("Undo", action: undo)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.ember)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .glassEffect(.regular, in: .capsule)
        .shadow(color: Color.ink.opacity(0.16), radius: 16, y: 6)
        .accessibilityElement(children: .contain)
    }
}
