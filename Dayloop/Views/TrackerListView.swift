import SwiftData
import SwiftUI

/// Streak at the top, then clean plan rows. Nothing else.
struct TrackerListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackerPlan.createdAt, order: .reverse) private var plans: [TrackerPlan]

    var addRequest: Int = 0

    @State private var isAddingPlan = false
    @State private var editingPlan: TrackerPlan?

    private var bestCurrentStreak: Int {
        plans.map(\.currentStreak).max() ?? 0
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DayloopBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        header
                            .padding(.bottom, 28)

                        if plans.isEmpty {
                            emptyState
                        } else {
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
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        delete(plan)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }

                                if plan.id != plans.last?.id {
                                    Rectangle()
                                        .fill(Color.hairline)
                                        .frame(height: 1)
                                }
                            }
                        }

                        Color.clear.frame(height: 110)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                }
                .scrollIndicators(.hidden)
            }
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .onChange(of: addRequest) { _, _ in
                isAddingPlan = true
            }
            .task {
                for plan in plans {
                    await StreakCare.applyAutoFreezeIfNeeded(to: plan)
                }
            }
            .sheet(isPresented: $isAddingPlan) {
                TrackerEditorView(plan: nil)
            }
            .sheet(item: $editingPlan) { plan in
                TrackerEditorView(plan: plan)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            DayloopLogoMark(size: 44)
            VStack(alignment: .leading, spacing: 6) {
            Text("Tracker")
                .font(.serif(.largeTitle))
                .foregroundStyle(Color.ink)

            if !plans.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "flame.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(bestCurrentStreak > 0 ? Color.ember : Color.inkSecondary)
                    Text("\(bestCurrentStreak) day streak")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSecondary)
                        .contentTransition(.numericText())
                }
            }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func planRow(_ plan: TrackerPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.title)
                        .font(.serif(.title3))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                    Text(planStatus(plan))
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }

                Spacer(minLength: 8)

                if let today = plan.todayDay, !plan.isComplete {
                    FillCheckbox(
                        isChecked: today.isCompleted,
                        color: plan.colorOption.color,
                        size: 30
                    ) {
                        toggleToday(plan: plan, day: today)
                    }
                    .accessibilityLabel("Check off today for \(plan.title)")
                } else if plan.isComplete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.doneGreen)
                        .accessibilityLabel("Completed")
                }
            }

            ProgressBar(progress: plan.progress, color: plan.colorOption.color)
        }
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(plan.title), \(planStatus(plan))")
    }

    private func planStatus(_ plan: TrackerPlan) -> String {
        if plan.isComplete {
            return "Complete"
        }
        if let today = plan.todayDay {
            return "Day \(today.dayNumber) of \(plan.totalDays)"
        }
        if plan.startDate > Date() {
            return "Starts \(plan.startDate.formatted(.dateTime.day().month(.abbreviated)))"
        }
        if let next = plan.nextIncompleteDay {
            return "Day \(next.dayNumber) of \(plan.totalDays)"
        }
        return "\(plan.completedCount) of \(plan.totalDays) days"
    }

    private var emptyState: some View {
        PaperEmptyState(
            icon: "flame",
            title: "Start a streak",
            message: "Name the work and pick your days, like DSA for 10 days.",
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
