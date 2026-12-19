import SwiftUI

struct QuickAddTaskSheet: View {
    @Environment(\.appDatabase) private var database
    @Environment(\.dismiss) private var dismiss

    @ViewState private var draft: QuickAddTaskDraft
    @ViewState private var isSubmitting = false
    @ViewState private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case details
    }

    init(initialDraft: QuickAddTaskDraft = QuickAddTaskDraft()) {
        _draft = ViewState(wrappedValue: initialDraft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
                TextField(
                    "Task title",
                    text: $draft.title,
                    prompt: Text("New task").foregroundStyle(TaskifyTheme.Colors.textSecondary.opacity(0.6))
                )
                .textFieldStyle(.plain)
                .font(TaskifyTheme.Typography.sheetInputTitle)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .focused($focusedField, equals: .title)
                .onSubmit {
                    submitIfValid()
                }
                .accessibilityLabel("Task title")

                TextField(
                    "Task notes",
                    text: $draft.details,
                    prompt: Text("Add notes…").foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.8)),
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(TaskifyTheme.Typography.body)
                .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                .lineLimit(1...5)
                .focused($focusedField, equals: .details)
                .accessibilityLabel("Task notes")
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, TaskifyTheme.Spacing.md + 2)

            VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.sm) {
                dueDateRow

                if draft.duePreset == .custom {
                    customDateRow
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                priorityRow
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)

            if let errorMessage {
                Text(errorMessage)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.overdue)
                    .padding(.horizontal, 20)
                    .padding(.bottom, TaskifyTheme.Spacing.sm)
            }

            TaskifyHairline()

            HStack(spacing: TaskifyTheme.Spacing.xs) {
                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Add Task") {
                    submitIfValid()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!draft.canSubmit || isSubmitting)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, TaskifyTheme.Spacing.sm)
        }
        .frame(width: TaskifyTheme.Layout.quickAddWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(TaskifyTheme.Colors.canvas)
        .task {
            focusedField = .title
        }
    }

    private var dueDateRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            metadataLabel("Due", systemImage: "calendar")

            HStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                ForEach(QuickAddDuePreset.allCases) { preset in
                    QuickAddChip(
                        title: preset.title,
                        isSelected: draft.duePreset == preset,
                        activeForeground: dueActiveForeground(preset),
                        activeBackground: dueActiveBackground(preset)
                    ) {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            draft.duePreset = preset
                        }
                    }
                }
            }
        }
    }

    private var customDateRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.sm) {
            DatePicker(
                "Due date",
                selection: $draft.customDueDate,
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
            .labelsHidden()

            DueDatePill(date: draft.customDueDate, showsIcon: false)

            Spacer()
        }
        .padding(.leading, 72)
    }

    private var priorityRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            metadataLabel("Priority", systemImage: "flag")

            HStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                ForEach(TaskPriority.allCases, id: \.self) { priority in
                    QuickAddChip(
                        title: priority.displayTitle,
                        isSelected: draft.priority == priority,
                        activeForeground: priorityActiveForeground(priority),
                        activeBackground: priorityActiveBackground(priority),
                        leading: {
                            if priority != .none {
                                TaskPriorityIndicator(priority: priority)
                            }
                        }
                    ) {
                        withAnimation(TaskifyTheme.Animation.quick) {
                            draft.priority = priority
                        }
                    }
                }
            }
        }
    }

    private func metadataLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .regular))
            Text(title)
                .font(TaskifyTheme.Typography.caption)
        }
        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
        .frame(width: 64, alignment: .leading)
    }

    private func dueActiveForeground(_ preset: QuickAddDuePreset) -> Color {
        switch preset {
        case .none: TaskifyTheme.Colors.textPrimary
        case .today, .tomorrow, .custom: TaskifyTheme.Colors.today
        }
    }

    private func dueActiveBackground(_ preset: QuickAddDuePreset) -> Color {
        switch preset {
        case .none: Color.primary.opacity(0.09)
        case .today, .tomorrow, .custom: TaskifyTheme.Colors.todayFill
        }
    }

    private func priorityActiveForeground(_ priority: TaskPriority) -> Color {
        switch priority {
        case .none: TaskifyTheme.Colors.textPrimary
        case .low: TaskifyTheme.Colors.priorityLow
        case .medium: TaskifyTheme.Colors.priorityMedium
        case .high: TaskifyTheme.Colors.priorityHigh
        }
    }

    private func priorityActiveBackground(_ priority: TaskPriority) -> Color {
        switch priority {
        case .none, .low: Color.primary.opacity(0.09)
        case .medium: TaskifyTheme.Colors.priorityMediumFill
        case .high: TaskifyTheme.Colors.priorityHighFill
        }
    }

    private func submitIfValid() {
        guard draft.canSubmit, !isSubmitting else { return }
        guard let database else {
            errorMessage = "Database is unavailable."
            return
        }

        isSubmitting = true
        errorMessage = nil
        let snapshot = draft

        Task {
            do {
                try await snapshot.submit(to: database.tasks)
                dismiss()
            } catch {
                isSubmitting = false
                errorMessage = "Could not save task. Please try again."
            }
        }
    }
}

private struct QuickAddChip<Leading: View>: View {
    let title: String
    let isSelected: Bool
    let activeForeground: Color
    let activeBackground: Color
    private let leading: Leading
    let action: () -> Void

    @ViewState private var isHovered = false

    init(
        title: String,
        isSelected: Bool,
        activeForeground: Color,
        activeBackground: Color,
        @ViewBuilder leading: () -> Leading,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.activeForeground = activeForeground
        self.activeBackground = activeBackground
        self.leading = leading()
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                leading
                Text(title)
                    .font(TaskifyTheme.Typography.caption.weight(isSelected ? .medium : .regular))
            }
            .foregroundStyle(isSelected ? activeForeground : TaskifyTheme.Colors.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var backgroundColor: Color {
        if isSelected {
            activeBackground
        } else if isHovered {
            TaskifyTheme.Colors.hoverFill
        } else {
            TaskifyTheme.Colors.subtleFill
        }
    }

    private var borderColor: Color {
        isSelected ? activeForeground.opacity(0.22) : .clear
    }
}

private extension QuickAddChip where Leading == EmptyView {
    init(
        title: String,
        isSelected: Bool,
        activeForeground: Color,
        activeBackground: Color,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            isSelected: isSelected,
            activeForeground: activeForeground,
            activeBackground: activeBackground,
            leading: { EmptyView() },
            action: action
        )
    }
}
