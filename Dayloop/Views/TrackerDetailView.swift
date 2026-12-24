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
                        .padding(.bottom, 22)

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
                .padding(.top, 10)
            }
            .scrollIndicators(.hidden)

            if showConfetti {
                ConfettiView()
                    .ignoresSafeArea()
            }

            if let celebrationMessage {
                VStack {
                    Spacer()
                    Label(celebrationMessage, systemImage: "party.popper.fill")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 54)
                        .background(Color.orange.gradient, in: Capsule())
                        .shadow(color: Color.black.opacity(0.3), radius: 18, y: 8)
                        .padding(.bottom, 104)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .allowsHitTesting(false)
            }
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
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
                    Image(systemName: "ellipsis.circle.fill")
                        .foregroundStyle(.white)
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
        .sensoryFeedback(.success, trigger: checkCount)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: celebrationMessage)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                ZStack {
                    ProgressRing(progress: plan.progress, color: plan.colorOption.color, lineWidth: 10, size: 92)
                    VStack(spacing: 1) {
                        Text("\(plan.percentComplete)%")
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text("done")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 9) {
                        Image(systemName: plan.iconName)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(plan.colorOption.color)
                        Text(plan.title)
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    Text("\(plan.completedCount) of \(plan.totalDays) days complete")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.76))
                    Text("\(plan.startDate.formatted(.dateTime.day().month(.abbreviated))) to \(plan.endDate.formatted(.dateTime.day().month(.abbreviated).year()))")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                statPill(icon: "flame.fill", value: "\(plan.currentStreak)", label: "current streak", color: .orange)
                statPill(icon: "trophy.fill", value: "\(plan.bestStreak)", label: "best streak", color: .yellow)
                statPill(icon: "calendar.badge.checkmark", value: "\(plan.totalDays - plan.completedCount)", label: "days left", color: .teal)
            }

            WeekDots(completedDates: plan.completedDates)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .dayloopCard()
    }

    private func statPill(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(value)
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.66))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }

    private var treeTitle: some View {
        HStack(spacing: 10) {
            Image(systemName: plan.iconName)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(plan.colorOption.gradient, in: Circle())
                .shadow(color: plan.colorOption.color.opacity(0.45), radius: 10, y: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(plan.title)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("Tap a circle to fill the day")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.68))
            }
            Spacer()
            StreakFlameBadge(streak: plan.currentStreak)
        }
        .padding(.bottom, 6)
    }

    private func treeRow(day: TrackerDay, isFirst: Bool, isLast: Bool) -> some View {
        HStack(alignment: .center, spacing: 0) {
            // Trunk and node
            ZStack {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(trunkColor(above: day))
                        .frame(width: 4)
                        .frame(maxHeight: .infinity)
                        .opacity(isFirst ? 0 : 1)
                    Rectangle()
                        .fill(trunkColor(below: day))
                        .frame(width: 4)
                        .frame(maxHeight: .infinity)
                        .opacity(isLast ? 0 : 1)
                }
                .frame(width: 4)

                FillCheckbox(
                    isChecked: day.isCompleted,
                    color: plan.colorOption.color,
                    size: day.isToday ? 42 : 36
                ) {
                    toggle(day)
                }
                .overlay {
                    if day.isToday && !day.isCompleted {
                        Circle()
                            .strokeBorder(plan.colorOption.color.opacity(0.85), lineWidth: 2)
                            .frame(width: 52, height: 52)
                    }
                }
            }
            .frame(width: 56)
            .frame(maxHeight: .infinity)

            // Branch
            Rectangle()
                .fill(day.isCompleted ? plan.colorOption.color : Color.white.opacity(0.28))
                .frame(width: 24, height: 4)
                .clipShape(Capsule())

            // Day card
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Day \(day.dayNumber)")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(day.isFuture && !day.isCompleted ? 0.62 : 1))
                        if day.isToday {
                            Text("TODAY")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(plan.colorOption.gradient, in: Capsule())
                        }
                        if day.isCompleted {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                                .accessibilityHidden(true)
                        }
                    }

                    Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.66))

                    if !day.note.isEmpty {
                        Text(day.note)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                Button {
                    noteDay = day
                } label: {
                    Image(systemName: day.note.isEmpty ? "square.and.pencil" : "note.text")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.72))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.note.isEmpty ? "Add note for Day \(day.dayNumber)" : "Edit note for Day \(day.dayNumber)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                day.isToday
                    ? AnyShapeStyle(plan.colorOption.color.opacity(0.24))
                    : AnyShapeStyle(Color.white.opacity(day.isFuture && !day.isCompleted ? 0.07 : 0.12)),
                in: RoundedRectangle(cornerRadius: 21, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .strokeBorder(
                        day.isToday ? plan.colorOption.color.opacity(0.75) : Color.white.opacity(0.13),
                        lineWidth: day.isToday ? 1.6 : 1
                    )
            }
            .padding(.vertical, 5)
        }
        .frame(minHeight: 84)
        .accessibilityElement(children: .contain)
    }

    private func trunkColor(above day: TrackerDay) -> Color {
        day.isCompleted ? plan.colorOption.color : Color.white.opacity(0.28)
    }

    private func trunkColor(below day: TrackerDay) -> Color {
        day.isCompleted ? plan.colorOption.color : Color.white.opacity(0.28)
    }

    private func toggle(_ day: TrackerDay) {
        let wasComplete = plan.isComplete
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
            day.isCompleted.toggle()
            day.completedAt = day.isCompleted ? Date() : nil
        }

        if day.isCompleted {
            checkCount += 1
            if plan.isComplete && !wasComplete {
                celebrate(message: "\(plan.title) complete. You did every day.")
            } else if StreakEngine.isMilestone(plan.currentStreak) {
                celebrate(message: "\(plan.currentStreak)-day streak. The flame is proud.")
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

private struct DayNoteEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var day: TrackerDay
    let planTitle: String

    @State private var note: String

    init(day: TrackerDay, planTitle: String) {
        self.day = day
        self.planTitle = planTitle
        _note = State(initialValue: day.note)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What did you do today?", text: $note, axis: .vertical)
                        .lineLimit(4...8)
                } header: {
                    Text("\(planTitle), Day \(day.dayNumber)")
                } footer: {
                    Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                }
            }
            .navigationTitle("Day \(day.dayNumber) Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        day.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
