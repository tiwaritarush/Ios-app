import SwiftData
import SwiftUI

struct TrackerEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let plan: TrackerPlan?

    @State private var title: String
    @State private var totalDays: Int
    @State private var startDate: Date
    @State private var colorOption: AppColorOption
    @State private var iconName: String
    @State private var reminderEnabled: Bool
    @State private var reminderTime: Date

    private let iconChoices = [
        "flame.fill",
        "book.fill",
        "chevron.left.forwardslash.chevron.right",
        "dumbbell.fill",
        "brain.head.profile",
        "pencil.and.outline",
        "target",
        "music.note",
        "heart.fill",
        "laptopcomputer"
    ]

    init(plan: TrackerPlan?) {
        self.plan = plan
        _title = State(initialValue: plan?.title ?? "")
        _totalDays = State(initialValue: plan?.totalDays ?? 10)
        _startDate = State(initialValue: plan?.startDate ?? Date())

        let savedColor = plan.map { AppColorOption.named($0.colorName) } ?? .orange
        _colorOption = State(initialValue: savedColor)
        _iconName = State(initialValue: plan?.iconName ?? "flame.fill")
        _reminderEnabled = State(initialValue: plan?.reminderEnabled ?? true)

        var components = DateComponents()
        components.hour = plan?.reminderHour ?? 20
        components.minute = plan?.reminderMinute ?? 0
        let defaultReminder = Calendar.current.date(from: components) ?? Date()
        _reminderTime = State(initialValue: defaultReminder)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && totalDays >= 1
    }

    private var endDate: Date {
        Calendar.current.date(byAdding: .day, value: max(0, totalDays - 1), to: startDate) ?? startDate
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("The work") {
                    TextField("e.g. DSA", text: $title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .textInputAutocapitalization(.words)
                }

                Section("How many days?") {
                    HStack {
                        Text("\(totalDays)")
                            .font(.system(size: 42, weight: .heavy, design: .rounded))
                            .foregroundStyle(colorOption.color)
                            .contentTransition(.numericText())
                        Text(totalDays == 1 ? "day" : "days")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Stepper("Days", value: $totalDays.animation(), in: 1...365)
                            .labelsHidden()
                    }

                    Slider(
                        value: Binding(
                            get: { Double(totalDays) },
                            set: { totalDays = Int($0.rounded()) }
                        ),
                        in: 1...100,
                        step: 1
                    )
                    .tint(colorOption.color)

                    HStack(spacing: 8) {
                        ForEach([7, 10, 21, 30, 100], id: \.self) { preset in
                            Button("\(preset)") {
                                withAnimation { totalDays = preset }
                            }
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(totalDays == preset ? Color.white : colorOption.color)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                totalDays == preset ? AnyShapeStyle(colorOption.color.gradient) : AnyShapeStyle(colorOption.color.opacity(0.13)),
                                in: Capsule()
                            )
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(preset) days")
                            .accessibilityAddTraits(totalDays == preset ? [.isSelected] : [])
                        }
                    }
                }

                Section("Schedule") {
                    DatePicker("Start date", selection: $startDate, displayedComponents: .date)
                    LabeledContent("Ends") {
                        Text(endDate.formatted(.dateTime.day().month(.abbreviated).year()))
                    }
                    Toggle("Daily streak reminder", isOn: $reminderEnabled)
                        .onChange(of: reminderEnabled) { _, enabled in
                            if enabled {
                                Task { _ = await NotificationManager.requestPermission() }
                            }
                        }
                    if reminderEnabled {
                        DatePicker("Remind me at", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }
                }

                Section("Color") {
                    HStack(spacing: 14) {
                        ForEach(AppColorOption.allCases) { option in
                            Button {
                                withAnimation { colorOption = option }
                            } label: {
                                Circle()
                                    .fill(option.gradient)
                                    .frame(width: 42, height: 42)
                                    .overlay {
                                        if colorOption == option {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 16, weight: .heavy))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .overlay {
                                        Circle().strokeBorder(Color.primary.opacity(colorOption == option ? 0.35 : 0.08), lineWidth: 2)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.title)
                            .accessibilityAddTraits(colorOption == option ? [.isSelected] : [])
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }

                Section("Icon") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 12)], spacing: 12) {
                        ForEach(iconChoices, id: \.self) { icon in
                            Button {
                                withAnimation { iconName = icon }
                            } label: {
                                Image(systemName: icon)
                                    .font(.system(size: 21, weight: .bold))
                                    .foregroundStyle(iconName == icon ? Color.white : colorOption.color)
                                    .frame(width: 52, height: 52)
                                    .background(
                                        iconName == icon ? AnyShapeStyle(colorOption.color.gradient) : AnyShapeStyle(colorOption.color.opacity(0.13)),
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(icon)
                            .accessibilityAddTraits(iconName == icon ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(plan == nil ? "New Tracker" : "Edit Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(plan == nil ? "Create" : "Save") { save() }
                        .fontWeight(.bold)
                        .disabled(!canSave)
                }
            }
            .sensoryFeedback(.selection, trigger: totalDays)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let calendar = Calendar.current
        let reminderComponents = calendar.dateComponents([.hour, .minute], from: reminderTime)
        let savedPlan: TrackerPlan

        if let plan {
            let previousByDayNumber = Dictionary(
                uniqueKeysWithValues: plan.days.map { ($0.dayNumber, $0) }
            )

            plan.title = cleanTitle
            plan.totalDays = totalDays
            plan.startDate = calendar.startOfDay(for: startDate)
            plan.colorName = colorOption.rawValue
            plan.iconName = iconName
            plan.reminderEnabled = reminderEnabled
            plan.reminderHour = reminderComponents.hour ?? 20
            plan.reminderMinute = reminderComponents.minute ?? 0

            // Rebuild the tree for the new range, preserving completion and
            // notes for day numbers that still exist.
            let oldDays = plan.days
            plan.days = []
            for day in oldDays where day.dayNumber > totalDays {
                modelContext.delete(day)
            }
            var rebuilt: [TrackerDay] = []
            for dayNumber in 1...totalDays {
                let date = calendar.date(
                    byAdding: .day,
                    value: dayNumber - 1,
                    to: calendar.startOfDay(for: startDate)
                ) ?? startDate
                if let existing = previousByDayNumber[dayNumber] {
                    existing.date = calendar.startOfDay(for: date)
                    existing.plan = plan
                    rebuilt.append(existing)
                } else {
                    let day = TrackerDay(dayNumber: dayNumber, date: date, plan: plan)
                    modelContext.insert(day)
                    rebuilt.append(day)
                }
            }
            plan.days = rebuilt
            savedPlan = plan
        } else {
            let newPlan = TrackerPlan(
                title: cleanTitle,
                totalDays: totalDays,
                startDate: startDate,
                colorName: colorOption.rawValue,
                iconName: iconName,
                reminderEnabled: reminderEnabled,
                reminderHour: reminderComponents.hour ?? 20,
                reminderMinute: reminderComponents.minute ?? 0
            )
            modelContext.insert(newPlan)
            for dayNumber in 1...totalDays {
                let date = calendar.date(
                    byAdding: .day,
                    value: dayNumber - 1,
                    to: calendar.startOfDay(for: startDate)
                ) ?? startDate
                let day = TrackerDay(dayNumber: dayNumber, date: date, plan: newPlan)
                modelContext.insert(day)
                newPlan.days.append(day)
            }
            savedPlan = newPlan
        }

        Task { await NotificationManager.scheduleTrackerReminder(for: savedPlan) }
        dismiss()
    }
}
