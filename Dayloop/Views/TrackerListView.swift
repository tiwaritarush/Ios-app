import SwiftData
import SwiftUI

struct TrackerListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackerPlan.createdAt, order: .reverse) private var plans: [TrackerPlan]
    @Query private var allDays: [TrackerDay]

    var addRequest: Int = 0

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
                    LazyVStack(alignment: .leading, spacing: 0) {
                        streakHeader
                            .padding(.bottom, 8)

                        if plans.isEmpty {
                            emptyState
                                .padding(.top, 16)
                        } else {
                            DayloopSectionHeader(title: "Your trackers", count: plans.count)
                                .padding(.top, 18)
                                .padding(.bottom, 4)

                            ForEach(plans) { plan in
                                NavigationLink {
                                    TrackerDetailView(plan: plan)
                                } label: {
                                    planRow(plan)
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

                                if plan.id != plans.last?.id {
                                    Rectangle()
                                        .fill(Color.hairline)
                                        .frame(height: 1)
                                        .padding(.leading, 60)
                                }
                            }
                        }

                        Color.clear.frame(height: 104)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                }
                .scrollIndicators(.hidden)

            }
            .navigationTitle("Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: addRequest) { _, _ in
                isAddingPlan = true
            }
            .task {
                for plan in plans {
                    await StreakCare.applyAutoFreezeIfNeeded(to: plan)
                }
            }
            .tint(Color.ember)
            .sheet(isPresented: $isAddingPlan) {
                TrackerEditorView(plan: nil)
            }
            .sheet(item: $editingPlan) { plan in
                TrackerEditorView(plan: plan)
            }
        }
    }

    // MARK: Header

    private var streakHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Current streak")
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.inkSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "flame.fill")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(bestCurrentStreak > 0 ? Color.ember : Color.inkSecondary)
                Text("\(bestCurrentStreak)")
                    .font(.serif(.largeTitle))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
                    .contentTransition(.numericText())
                Text(bestCurrentStreak == 1 ? "day" : "days")
                    .font(.serif(.title3, weight: .regular))
                    .foregroundStyle(Color.inkSecondary)
            }

            Text(streakSubtitle)
                .font(.body)
                .foregroundStyle(Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let plan = plans.max(by: { $0.currentStreak < $1.currentStreak }),
               !plans.isEmpty {
                Text("Best \(plan.bestStreak) · \(plan.totalCheckIns) check-ins · \(plan.freezesAvailable) freezes left")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
                if let milestone = plan.nextMilestone, milestone - plan.currentStreak <= 3,
                   plan.currentStreak > 0 {
                    Text("\(milestone - plan.currentStreak) more to \(milestone) days")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.ember)
                }
            }

            WeekDots(completedDates: completedDates)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var streakSubtitle: String {
        if plans.isEmpty {
            return "Pick a piece of work, give it a number of days, and check off one day at a time."
        }
        if bestCurrentStreak == 0 {
            return "No streak yet. Check off today and day one is on the page."
        }
        return "The loop is alive. One check today keeps it going."
    }

    // MARK: Plan rows

    private func planRow(_ plan: TrackerPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: plan.iconName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(plan.colorOption.color)
                    .frame(width: 46, height: 46)
                    .background(plan.colorOption.color.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text(plan.title)
                            .font(.serif(.title3))
                            .foregroundStyle(Color.ink)
                            .lineLimit(1)
                        if plan.isComplete {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(Color.doneGreen)
                                .accessibilityLabel("Completed")
                        }
                    }
                    Text(planStatus(plan))
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                if let today = plan.todayDay, !plan.isComplete {
                    FillCheckbox(
                        isChecked: today.isCompleted,
                        color: plan.colorOption.color,
                        size: 32
                    ) {
                        toggleToday(plan: plan, day: today)
                    }
                    .accessibilityLabel("Check off today for \(plan.title)")
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.inkSecondary)
                }
            }

            ProgressBar(progress: plan.progress, color: plan.colorOption.color)
                .padding(.leading, 60)

            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(plan.currentStreak > 0 ? Color.ember : Color.inkSecondary)
                    Text("\(plan.currentStreak) day streak")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSecondary)
                }
                Text("·")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                Text("\(plan.completedCount)/\(plan.totalDays) days")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
                Text("·")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                Text("\(plan.percentComplete)%")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
            }
            .padding(.leading, 60)
        }
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(plan.title), \(plan.percentComplete) percent complete, \(plan.currentStreak) day streak")
    }

    private func planStatus(_ plan: TrackerPlan) -> String {
        if plan.isComplete {
            return "Complete. Best streak \(plan.bestStreak) \(plan.bestStreak == 1 ? "day" : "days")."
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

    // MARK: Empty state

    private var emptyState: some View {
        PaperEmptyState(
            icon: "flame",
            title: "Start a streak",
            message: "Name the work and pick your days, like DSA for 10 days. Dayloop lays out Day 1 to Day 10, and each day you check off keeps the loop going.",
            buttonTitle: "Create a tracker",
            filledButton: true
        ) {
            isAddingPlan = true
        }
    }

    private func toggleToday(plan: TrackerPlan, day: TrackerDay) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            day.isCompleted.toggle()
            day.completedAt = day.isCompleted ? Date() : nil
            if day.isCompleted { day.stateRaw = "" }
        }
        Task { await NotificationManager.scheduleTrackerReminder(for: plan) }
    }

    private func delete(_ plan: TrackerPlan) {
        NotificationManager.cancelTrackerReminder(for: plan.id)
        withAnimation {
            modelContext.delete(plan)
        }
    }
}
