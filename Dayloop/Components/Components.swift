import SwiftUI

/// Vibrant gradient backdrop shared by both tabs. Content sits on solid cards
/// above it; Liquid Glass is reserved for floating controls and navigation.
struct DayloopBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.08, blue: 0.32),
                    Color(red: 0.30, green: 0.16, blue: 0.62),
                    Color(red: 0.05, green: 0.42, blue: 0.48)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color.orange.opacity(0.35))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: 170, y: -360)
            Circle()
                .fill(Color.teal.opacity(0.40))
                .frame(width: 300, height: 300)
                .blur(radius: 90)
                .offset(x: -180, y: 330)
            Circle()
                .fill(Color.pink.opacity(0.28))
                .frame(width: 240, height: 240)
                .blur(radius: 80)
                .offset(x: 190, y: 430)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Circular progress ring with a rounded cap, used for plans and daily progress.
struct ProgressRing: View {
    var progress: Double
    var color: Color
    var lineWidth: CGFloat = 9
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(
                    color.gradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.55, dampingFraction: 0.8), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The satisfying circular checkbox that fills with color when checked.
struct FillCheckbox: View {
    var isChecked: Bool
    var color: Color
    var size: CGFloat = 34
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isChecked ? AnyShapeStyle(color.gradient) : AnyShapeStyle(Color.white.opacity(0.14)))
                Circle()
                    .strokeBorder(isChecked ? Color.clear : Color.white.opacity(0.45), lineWidth: 2)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .scaleEffect(isChecked ? 1 : 0.2)
                    .opacity(isChecked ? 1 : 0)
            }
            .frame(width: size, height: size)
            .shadow(color: isChecked ? color.opacity(0.45) : .clear, radius: 8, y: 3)
            .animation(.spring(response: 0.35, dampingFraction: 0.62), value: isChecked)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(isChecked ? "Completed" : "Not completed")
        .accessibilityHint(isChecked ? "Double tap to undo" : "Double tap to complete")
    }
}

/// Duolingo-style streak flame with the current streak count.
struct StreakFlameBadge: View {
    var streak: Int
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "flame.fill")
                .foregroundStyle(
                    streak > 0
                        ? AnyShapeStyle(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom))
                        : AnyShapeStyle(Color.white.opacity(0.35))
                )
            Text("\(streak)")
                .font(.system(size: compact ? 15 : 18, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, compact ? 10 : 13)
        .padding(.vertical, compact ? 6 : 8)
        .background(Color.white.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak) day streak")
    }
}

/// Seven dots for the last seven days, filled when anything was completed.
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
        HStack(spacing: 8) {
            ForEach(lastSevenDays, id: \.self) { day in
                let done = completedDates.contains { Calendar.current.isDate($0, inSameDayAs: day) }
                let isToday = Calendar.current.isDateInToday(day)
                VStack(spacing: 5) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(isToday ? 1 : 0.65))
                    Circle()
                        .fill(done ? AnyShapeStyle(LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.16)))
                        .frame(width: 26, height: 26)
                        .overlay {
                            if done {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .heavy))
                                    .foregroundStyle(.white)
                            } else if isToday {
                                Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.5)
                            }
                        }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last seven days activity")
    }
}

struct Chip: View {
    var icon: String
    var text: String
    var color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.16), in: Capsule())
    }
}

/// Lightweight confetti made of SwiftUI shapes. Deterministic piece layout so
/// it never needs random state, and it respects Reduce Motion.
struct ConfettiView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate = false

    private let colors: [Color] = [.orange, .yellow, .teal, .pink, .indigo, .green]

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
    /// Solid content card surface. Deliberately not glass: glass is for controls.
    func dayloopCard(cornerRadius: CGFloat = 24) -> some View {
        self
            .background(Color.white.opacity(0.13), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.16), radius: 16, y: 8)
    }
}
