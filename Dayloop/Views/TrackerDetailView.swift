import SwiftData
import SwiftUI

struct TrackerDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var plan: TrackerPlan

    @State private var editingPlan = false
    @State private var noteDay: TrackerDay?
    @State private var showDeleteConfirmation = false
    @State private var showConfetti = false
    @State private var celebrationMessage: String?
    @State private var checkCount = 0

    var body: some View {
        ZStack {
            DayloopBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.bottom, 26)

                    treeTitle

                    ForEach(Array(plan.sortedDays.enumerated()), id: \.element.id) { index, day in
                        treeRow(
                            day: day,
                            isFirst: index == 0,
                            isLast: index == plan.sortedDays.count - 1
                        )
                    }

                    Color.clear.frame(height: 110)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .scrollIndicators(.hidden)

            if showConfetti {
                ConfettiView()
                    .ignoresSafeArea()
            }

            if let celebrationMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ember)
                        Text(celebrationMessage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.paper)
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
                    .background(Color.ink, in: Capsule())
                    .shadow(color: Color.ink.opacity(0.22), radius: 16, y: 6)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 104)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .allowsHitTesting(false)
            }
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .tint(Color.ember)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        editingPlan = true
                    } label: {
                        Label("Edit tracker", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete tracker", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Tracker options")
            }
        }
        .sheet(isPresented: $editingPlan) {
            TrackerEditorView(plan: plan)
        }
        .sheet(item: $noteDay) { day in
            DayNoteEditorView(day: day, planTitle: plan.title)
        }
        .confirmationDialog(
            "Delete \(plan.title)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete tracker", role: .destructive) {
                NotificationManager.cancelTrackerReminder(for: plan.id)
                modelContext.delete(plan)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the tracker, its days, notes, and reminder.")
        }
        .task {
            await StreakCare.applyAutoFreezeIfNeeded(to: plan)
        }
        .sensoryFeedback(.success, trigger: checkCount)
        .animation(.easeInOut(duration: 0.22), value: celebrationMessage)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: plan.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(plan.colorOption.color)
                    .frame(width: 52, height: 52)
                    .background(plan.colorOption.color.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.title)
                        .font(.serif(.largeTitle))
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                    Text("\(plan.startDate.formatted(.dateTime.day().month(.abbreviated))) to \(plan.endDate.formatted(.dateTime.day().month(.abbreviated).year()))")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                ProgressBar(progress: plan.progress, color: plan.colorOption.color)
                Text("\(plan.completedCount) of \(plan.totalDays) days complete · \(plan.percentComplete)%")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
                    .contentTransition(.numericText())
            }

            statsRow

            if let milestone = plan.nextMilestone, plan.currentStreak > 0,
               milestone - plan.currentStreak <= 3 {
                Text("\(milestone - plan.currentStreak) more to \(milestone) days. One box keeps today alive.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ember)
            } else if !plan.minimumVersion.isEmpty, let today = plan.todayDay,
                      !today.isCompleted {
                Text("Hard day version: \(plan.minimumVersion)")
                    .font(.subheadline)
                    .italic()
                    .foregroundStyle(Color.inkSecondary)
            }

            if let forecast = plan.forecastFinishDate, !plan.isComplete {
                Text("At one day at a time, you finish around \(forecast.formatted(.dateTime.day().month(.wide))).")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkSecondary)
            }

            todayActions

            VStack(alignment: .leading, spacing: 8) {
                Text("Last 7 days")
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.inkSecondary)
                WeekDots(completedDates: plan.completedDates)
            }
        }
    }

    /// Three plain columns separated by hairlines. No pills, no cards.
    private var statsRow: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: 1)
            HStack(alignment: .top, spacing: 0) {
                statColumn(
                    value: "\(plan.currentStreak)",
                    label: "Current streak",
                    icon: "flame.fill",
                    iconColor: plan.currentStreak > 0 ? Color.ember : Color.inkSecondary
                )
                statDivider
                statColumn(value: "\(plan.bestStreak)", label: "Best streak")
                statDivider
                statColumn(value: "\(plan.totalCheckIns)", label: "Check-ins")
                statDivider
                statColumn(value: "\(plan.freezesAvailable)", label: "Freezes", icon: "snowflake")
            }
            .padding(.vertical, 14)
            Rectangle()
                .fill(Color.hairline)
                .frame(height: 1)
        }
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Color.hairline)
            .frame(width: 1, height: 40)
    }

    private func statColumn(value: String, label: String, icon: String? = nil, iconColor: Color = .inkSecondary) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(iconColor)
                }
                Text(value)
                    .font(.serif(.title2))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
                    .contentTransition(.numericText())
            }
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }

    // MARK: Today actions

    @ViewBuilder
    private var todayActions: some View {
        if let today = plan.todayDay, !plan.isComplete {
            VStack(alignment: .leading, spacing: 10) {
                if StreakCare.needsRepair(plan: plan) {
                    Text("Paused, not lost. Best is \(plan.bestStreak) and the tree keeps every day you did. Check today to pick the rhythm back up.")
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button {
                        toggle(today)
                    } label: {
                        Label(
                            today.isCompleted ? "Today done" : "Check today",
                            systemImage: today.isCompleted ? "checkmark.circle.fill" : "checkmark.circle"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.ember)

                    if !today.isCompleted {
                        Button {
                            restToday(today)
                        } label: {
                            Label("Rest today", systemImage: "leaf.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                                .padding(.horizontal, 6)
                        }
                        .buttonStyle(.glass)
                    }
                    Spacer(minLength: 0)
                    GlassStreakChip(streak: plan.currentStreak, freezes: plan.freezesAvailable)
                }
            }
        }
    }

    private func restToday(_ day: TrackerDay) {
        withAnimation(.easeInOut(duration: 0.2)) {
            day.stateRaw = "rest"
            day.isCompleted = false
            day.completedAt = nil
        }
        celebrationMessage = "Resting. Your streak is safe."
        Task {
            await NotificationManager.scheduleTrackerReminder(for: plan)
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation { celebrationMessage = nil }
        }
    }

    // MARK: Tree

    private var treeTitle: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("The tree")
                    .font(.serif(.title3))
                    .foregroundStyle(Color.ink)
                Text("Tap a circle to fill the day")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkSecondary)
            }
            Spacer()
            StreakFlameBadge(streak: plan.currentStreak, compact: true)
        }
        .padding(.bottom, 8)
    }

    private func treeRow(day: TrackerDay, isFirst: Bool, isLast: Bool) -> some View {
        HStack(alignment: .center, spacing: 0) {
            // Trunk and node
            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(trunkColor(above: day))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .opacity(isFirst ? 0 : 1)
                    Rectangle()
                        .fill(trunkColor(below: day))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .opacity(isLast ? 0 : 1)
                }
                .frame(width: 2)

                Group {
                    if day.isRest || day.isFrozen {
                        ZStack {
                            Circle()
                                .fill(Color.surface)
                            Circle()
                                .strokeBorder(Color.hairline, lineWidth: 1.5)
                            Image(systemName: day.isFrozen ? "snowflake" : "leaf.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.inkSecondary)
                        }
                        .frame(width: 32, height: 32)
                        .accessibilityLabel(day.isFrozen ? "Freeze covered this day" : "Rest day")
                    } else {
                        FillCheckbox(
                            isChecked: day.isCompleted,
                            color: plan.colorOption.color,
                            size: day.isToday ? 38 : 32
                        ) {
                            toggle(day)
                        }
                    }
                }
                .overlay {
                    if day.isToday {
                        Circle()
                            .strokeBorder(Color.ember, lineWidth: 1.5)
                            .frame(width: 50, height: 50)
                    }
                }
            }
            .frame(width: 52)
            .frame(maxHeight: .infinity)

            // Curved branch from the trunk to the day.
            BranchShape()
                .stroke(
                    day.isCompleted ? plan.colorOption.color : Color.hairline,
                    style: StrokeStyle(lineWidth: day.isCompleted ? 2.5 : 2, lineCap: .round)
                )
                .frame(width: 26, height: 44)

            // Day content, directly on the paper. Today gets a faint ember wash.
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Day \(day.dayNumber)")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(day.isFuture && !day.isCompleted ? Color.inkSecondary : Color.ink)
                        if day.isToday {
                            Text("Today")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.ember)
                        }
                        if day.isRest {
                            Text("Rest")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.doneGreen)
                        }
                        if day.isFrozen {
                            Text("Freeze")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.inkSecondary)
                        }
                        if day.isCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.doneGreen)
                                .accessibilityHidden(true)
                        }
                    }

                    Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.inkSecondary)

                    if !day.note.isEmpty {
                        Text(day.note)
                            .font(.subheadline)
                            .italic()
                            .foregroundStyle(Color.inkSecondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                Button {
                    noteDay = day
                } label: {
                    Image(systemName: day.note.isEmpty ? "square.and.pencil" : "note.text")
                        .font(.body.weight(.medium))
                        .foregroundStyle(day.note.isEmpty ? Color.inkSecondary : Color.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.note.isEmpty ? "Add note for Day \(day.dayNumber)" : "Edit note for Day \(day.dayNumber)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(
                day.isToday ? Color.ember.opacity(0.07) : Color.clear,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .frame(minHeight: 76)
        .accessibilityElement(children: .contain)
    }

    private func trunkColor(above day: TrackerDay) -> Color {
        day.isCompleted ? plan.colorOption.color : Color.hairline
    }

    private func trunkColor(below day: TrackerDay) -> Color {
        day.isCompleted ? plan.colorOption.color : Color.hairline
    }

    private func toggle(_ day: TrackerDay) {
        let wasComplete = plan.isComplete
        let repairing = !day.isCompleted && day.isToday && StreakCare.needsRepair(plan: plan)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            day.isCompleted.toggle()
            day.completedAt = day.isCompleted ? Date() : nil
            if day.isCompleted {
                day.stateRaw = repairing ? "repaired" : ""
            }
        }

        if day.isCompleted {
            checkCount += 1
            if plan.isComplete && !wasComplete {
                celebrate(message: "\(plan.title) complete. Every day done.")
            } else if StreakEngine.isMilestone(plan.currentStreak) {
                celebrate(message: "\(plan.currentStreak)-day streak. Keep the loop going.")
            }
        }

        Task { await NotificationManager.scheduleTrackerReminder(for: plan) }
    }

    private func celebrate(message: String) {
        celebrationMessage = message
        showConfetti = true
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation {
                celebrationMessage = nil
                showConfetti = false
            }
        }
    }
}

/// A gentle curved branch from the trunk node out to the day row.
private struct BranchShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        path.move(to: CGPoint(x: rect.minX, y: midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: midY),
            control: CGPoint(x: rect.midX, y: midY + 16)
        )
        return path
    }
}

private struct DayNoteEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var day: TrackerDay
    let planTitle: String

    @State private var note: String

    init(day: TrackerDay, planTitle: String) {
        self._day = Bindable(wrappedValue: day)
        self.planTitle = planTitle
        _note = State(initialValue: day.note)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What did you do today?", text: $note, axis: .vertical)
                        .font(.body)
                        .lineLimit(4...8)
                } header: {
                    Text("\(planTitle), Day \(day.dayNumber)")
                } footer: {
                    Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("Day \(day.dayNumber) Note")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        day.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
