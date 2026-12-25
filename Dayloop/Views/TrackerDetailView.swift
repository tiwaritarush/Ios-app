import SwiftData
import SwiftUI

/// Title, streak, tree. Rest and repair appear only when they matter.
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
                        .padding(.bottom, 30)

                    ForEach(Array(plan.sortedDays.enumerated()), id: \.element.id) { index, day in
                        treeRow(
                            day: day,
                            isFirst: index == 0,
                            isLast: index == plan.sortedDays.count - 1
                        )
                    }

                    Color.clear.frame(height: 110)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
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
                    if let today = plan.todayDay, !today.isCompleted, !today.isRest {
                        Button {
                            restToday(today)
                        } label: {
                            Label("Rest today", systemImage: "leaf")
                        }
                    }
                    Button {
                        editingPlan = true
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete", systemImage: "trash")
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
        VStack(alignment: .leading, spacing: 10) {
            Text(plan.title)
                .font(.serif(.largeTitle))
                .foregroundStyle(Color.ink)
                .lineLimit(2)

            HStack(spacing: 7) {
                Image(systemName: "flame.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(plan.currentStreak > 0 ? Color.ember : Color.inkSecondary)
                Text(headerLine)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
                    .contentTransition(.numericText())
            }

            ProgressBar(progress: plan.progress, color: plan.colorOption.color)
                .padding(.top, 6)

            if StreakCare.needsRepair(plan: plan), let today = plan.todayDay, !today.isCompleted {
                Text("Paused, not lost. Check today to pick it back up.")
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
                    .padding(.top, 8)
            } else if let today = plan.todayDay, today.isRest {
                Text("Resting today. Your streak is safe.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headerLine: String {
        if plan.isComplete {
            return "Complete · best streak \(plan.bestStreak)"
        }
        return "\(plan.currentStreak) day streak · \(plan.completedCount) of \(plan.totalDays) days"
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

    private func treeRow(day: TrackerDay, isFirst: Bool, isLast: Bool) -> some View {
        HStack(alignment: .center, spacing: 0) {
            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(day.isCompleted ? plan.colorOption.color : Color.hairline)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .opacity(isFirst ? 0 : 1)
                    Rectangle()
                        .fill(day.isCompleted ? plan.colorOption.color : Color.hairline)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .opacity(isLast ? 0 : 1)
                }
                .frame(width: 2)

                Group {
                    if day.isRest || day.isFrozen {
                        ZStack {
                            Circle().fill(Color.surface)
                            Circle().strokeBorder(Color.hairline, lineWidth: 1.5)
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
                            size: day.isToday ? 36 : 30
                        ) {
                            toggle(day)
                        }
                    }
                }
                .overlay {
                    if day.isToday {
                        Circle()
                            .strokeBorder(Color.ember, lineWidth: 1.5)
                            .frame(width: 48, height: 48)
                    }
                }
            }
            .frame(width: 52)
            .frame(maxHeight: .infinity)

            BranchShape()
                .stroke(
                    day.isCompleted ? plan.colorOption.color : Color.hairline,
                    style: StrokeStyle(lineWidth: day.isCompleted ? 2.5 : 2, lineCap: .round)
                )
                .frame(width: 24, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("Day \(day.dayNumber)")
                        .font(.body.weight(day.isToday ? .semibold : .regular))
                        .foregroundStyle(day.isFuture && !day.isCompleted ? Color.inkSecondary : Color.ink)
                    if day.isToday {
                        Text("Today")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ember)
                    } else if day.isRest {
                        Text("Rest")
                            .font(.subheadline)
                            .foregroundStyle(Color.doneGreen)
                    } else if day.isFrozen {
                        Text("Freeze")
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSecondary)
                    }
                }

                Text(day.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)

                if !day.note.isEmpty {
                    Text(day.note)
                        .font(.subheadline)
                        .italic()
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(2)
                        .padding(.top, 2)
                }
            }
            .padding(.leading, 6)

            Spacer(minLength: 0)
        }
        .frame(minHeight: 68)
        .contentShape(Rectangle())
        .onTapGesture { noteDay = day }
        .accessibilityElement(children: .contain)
        .accessibilityHint("Double tap to add a note")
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
                celebrate(message: "\(plan.title) complete")
            } else if StreakEngine.isMilestone(plan.currentStreak) {
                celebrate(message: "\(plan.currentStreak)-day streak")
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
