import SwiftData
import SwiftUI

struct TrackerListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackerPlan.createdAt, order: .reverse) private var plans: [TrackerPlan]
    @Query private var allDays: [TrackerDay]

    @State private var isAddingPlan = false
    @State private var editingPlan: TrackerPlan?

    private var bestCurrentStreak: Int {
        plans.map(\.currentStreak).max() ?? 0
    }

    private var completedDates: [Date] {
        allDays.filter(\.isCompleted).map(\.date)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                DayloopBackground()

                ScrollView {
                    LazyVStack(spacing: 16) {
                        streakHeader

                        if plans.isEmpty {
                            emptyState
                        } else {
                            ForEach(plans) { plan in
                                NavigationLink {
                                    TrackerDetailView(plan: plan)
                                } label: {
                                    planCard(plan)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        editingPlan = plan
                                    } label: {
                                        Label("Edit tracker", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        delete(plan)
                                    } label: {
                                        Label("Delete tracker", systemImage: "trash")
                                    }
                                }
                            }
                        }

                        Color.clear.frame(height: 104)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                }
                .scrollIndicators(.hidden)

                addButton
                    .padding(.trailing, 22)
                    .padding(.bottom, 104)
            }
            .navigationTitle("Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(isPresented: $isAddingPlan) {
                TrackerEditorView(plan: nil)
            }
            .sheet(item: $editingPlan) { plan in
                TrackerEditorView(plan: plan)
            }
        }
    }

    private var streakHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom))
                        .frame(width: 72, height: 72)
                        .shadow(color: Color.orange.opacity(0.5), radius: 16, y: 6)
                    Image(systemName: "flame.fill")
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(bestCurrentStreak == 0 ? "Start your streak" : "\(bestCurrentStreak)-day streak")
                        .font(.system(size: 27, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Text(streakSubtitle)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            WeekDots(completedDates: completedDates)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .dayloopCard()
    }

    private var streakSubtitle: String {
        if plans.isEmpty {
            return "Create a tracker, pick your days, and keep the loop alive."
        }
        if bestCurrentStreak == 0 {
            return "Check off today to light the flame."
        }
        return "The flame is alive. One check today keeps it burning."
    }

    private func planCard(_ plan: TrackerPlan) -> some View {
        HStack(spacing: 16) {
            ZStack {
                ProgressRing(progress: plan.progress, color: plan.colorOption.color, lineWidth: 8, size: 72)
                Image(systemName: plan.iconName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Text(plan.title)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if plan.isComplete {
                        Image(systemName: "trophy.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Completed")
                    }
                }

                Text(planStatus(plan))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.74))

                HStack(spacing: 8) {
                    StreakFlameBadge(streak: plan.currentStreak, compact: true)
                    Chip(icon: "chart.bar.fill", text: "\(plan.percentComplete)%", color: plan.colorOption.color)
                    Chip(icon: "calendar", text: "\(plan.completedCount)/\(plan.totalDays)", color: .teal)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white.opacity(0.38))
        }
        .padding(18)
        .dayloopCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(plan.title), \(plan.percentComplete) percent complete, \(plan.currentStreak) day streak")
    }

    private func planStatus(_ plan: TrackerPlan) -> String {
        if plan.isComplete {
            return "Complete. Best streak \(plan.bestStreak) days."
        }
        if let today = plan.todayDay {
            return today.isCompleted
                ? "Today is done. Day \(today.dayNumber) of \(plan.totalDays)."
                : "Today is Day \(today.dayNumber) of \(plan.totalDays)."
        }
        if plan.startDate > Date() {
            return "Starts \(plan.startDate.formatted(.dateTime.day().month(.abbreviated)))"
        }
        if let next = plan.nextIncompleteDay {
            return "Next up: Day \(next.dayNumber) of \(plan.totalDays)."
        }
        return "\(plan.completedCount) of \(plan.totalDays) days done."
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white.opacity(0.92))
            Text("Build a streak tree")
                .font(.system(size: 23, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("Name the work, choose how many days, and watch Day 1, Day 2, Day 3 fill in one check at a time.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.74))
                .multilineTextAlignment(.center)

            Button {
                isAddingPlan = true
            } label: {
                Label("Create tracker", systemImage: "plus")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                    .background(Color.orange.gradient, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .dayloopCard()
    }

    private var addButton: some View {
        Button {
            isAddingPlan = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.orange).interactive(), in: .circle)
        .shadow(color: Color.black.opacity(0.28), radius: 18, y: 8)
        .accessibilityLabel("Add tracker")
    }

    private func delete(_ plan: TrackerPlan) {
        NotificationManager.cancelTrackerReminder(for: plan.id)
        withAnimation {
            modelContext.delete(plan)
        }
    }
}
