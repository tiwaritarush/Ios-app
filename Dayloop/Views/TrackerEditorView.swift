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
    @State private var minimumVersion: String
    @State private var cadence: String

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
        _minimumVersion = State(initialValue: plan?.minimumVersion ?? "")
        _cadence = State(initialValue: plan?.cadenceRaw ?? "daily")
    }

    private var commitTitle: String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Commit" : "Commit to \(totalDays) days"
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
                        .font(.serif(.title2))
                        .foregroundStyle(Color.ink)
                        .textInputAutocapitalization(.words)
                }

                Section("How many days?") {
                    HStack {
                        Text("\(totalDays)")
                            .font(.serif(.largeTitle))
                            .monospacedDigit()
                            .foregroundStyle(Color.ink)
                            .contentTransition(.numericText())
                        Text(totalDays == 1 ? "day" : "days")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.inkSecondary)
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
                    .tint(Color.ember)

                    HStack(spacing: 8) {
                        ForEach([7, 10, 21, 30, 100], id: \.self) { preset in
                            Button("\(preset)") {
                                withAnimation(.easeInOut(duration: 0.2)) { totalDays = preset }
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(totalDays == preset ? Color.white : Color.ink)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .background(
                                totalDays == preset ? Color.ember : Color.surface,
                                in: Capsule()
                            )
                            .overlay {
                                Capsule().strokeBorder(Color.hairline, lineWidth: 1)
                            }
                            .contentShape(Capsule())
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(preset) days")
                            .accessibilityAddTraits(totalDays == preset ? [.isSelected] : [])
                        }
                    }
                }

                Section("Rhythm") {
                    Picker("Cadence", selection: $cadence) {
                        Text("Every day").tag("daily")
                        Text("Weekdays").tag("weekdays")
                        Text("3 days a week").tag("weekly3")
                        Text("5 days a week").tag("weekly5")
                    }
                    TextField("Minimum version on a hard day", text: $minimumVersion)
                        .font(.body)
                    Text("One small check keeps the day alive. Two freezes protect the streak when life happens, and rest days never break it.")
                        .font(.caption)
                        .foregroundStyle(Color.inkSecondary)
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
                                withAnimation(.easeInOut(duration: 0.2)) { colorOption = option }
                            } label: {
                                Circle()
                                    .fill(option.color)
                                    .frame(width: 40, height: 40)
                                    .overlay {
                                        if colorOption == option {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .padding(4)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(
                                                colorOption == option ? Color.ink : Color.clear,
                                                lineWidth: 2
                                            )
                                    }
                                    .contentShape(Circle())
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
                                withAnimation(.easeInOut(duration: 0.2)) { iconName = icon }
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(iconName == icon ? colorOption.color : Color.inkSecondary)
                                    .frame(width: 52, height: 52)
                                    .background(
                                        iconName == icon ? colorOption.color.opacity(0.14) : Color.surface,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(
                                                iconName == icon ? colorOption.color : Color.hairline,
                                                lineWidth: 1
                                            )
                                    }
                                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(icon)
                            .accessibilityAddTraits(iconName == icon ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle(plan == nil ? "New Tracker" : "Edit Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(plan == nil ? commitTitle : "Save") { save() }
                        .fontWeight(.semibold)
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
            plan.minimumVersion = minimumVersion.trimmingCharacters(in: .whitespacesAndNewlines)
            plan.cadenceRaw = cadence
            plan.weeklyTarget = cadence == "weekly3" ? 3 : cadence == "weekly5" ? 5 : 7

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
            newPlan.minimumVersion = minimumVersion.trimmingCharacters(in: .whitespacesAndNewlines)
            newPlan.cadenceRaw = cadence
            newPlan.weeklyTarget = cadence == "weekly3" ? 3 : cadence == "weekly5" ? 5 : 7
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
