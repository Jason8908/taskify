import SwiftUI

struct QuickAddTaskSheet: View {
    @Environment(\.appDatabase) private var database
    @Environment(\.dismiss) private var dismiss

    private let referenceDate: Date
    private let calendar: Calendar
    private let locale: Locale
    private let onDismiss: (() -> Void)?

    @ViewState private var draft: QuickAddTaskDraft
    @ViewState private var isDatePickerExpanded: Bool
    @ViewState private var isSubmitting = false
    @ViewState private var errorMessage: String?
    @ViewState private var isCancelHovered = false
    @ViewState private var isAddHovered = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case details
    }

    init(
        initialDraft: QuickAddTaskDraft = QuickAddTaskDraft(),
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        onDismiss: (() -> Void)? = nil
    ) {
        _draft = ViewState(wrappedValue: initialDraft)
        _isDatePickerExpanded = ViewState(wrappedValue: initialDraft.duePreset == .custom)
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.onDismiss = onDismiss
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.sheet, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
                TextField(
                    "Task title",
                    text: $draft.title,
                    prompt: Text("New task").foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.75))
                )
                .textFieldStyle(.plain)
                .font(TaskifyTheme.Typography.sheetInputTitle)
                .tracking(TaskifyTheme.Tracking.snug)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .focused($focusedField, equals: .title)
                .onSubmit {
                    submitIfValid()
                }
                .accessibilityLabel("Task title")

                TextField(
                    "Task notes",
                    text: $draft.details,
                    prompt: Text("Add notes or details…").foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.75)),
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(TaskifyTheme.Typography.body)
                .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                .lineSpacing(2)
                .lineLimit(2...5)
                .focused($focusedField, equals: .details)
                .accessibilityLabel("Task notes")
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, TaskifyTheme.Spacing.md)

            VStack(alignment: .leading, spacing: 10) {
                dueDateRow

                if draft.duePreset == .custom {
                    customDateRow
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                priorityRow
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)

            if let errorMessage {
                HStack(spacing: TaskifyTheme.Spacing.xs) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 11.5, weight: .medium))
                    Text(errorMessage)
                        .font(TaskifyTheme.Typography.caption)
                }
                .foregroundStyle(TaskifyTheme.Colors.overdue)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(TaskifyTheme.Colors.overdueFill)
                )
                .padding(.horizontal, 22)
                .padding(.bottom, TaskifyTheme.Spacing.sm)
            }

            TaskifyHairline()

            actionBar
        }
        .frame(width: TaskifyTheme.Layout.quickAddWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(TaskifyTheme.Colors.elevatedSurface)
        .clipShape(cardShape)
        .overlay(
            cardShape
                .strokeBorder(TaskifyTheme.Colors.subtleBorder, lineWidth: 1)
                .allowsHitTesting(false)
        )
        .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.sheet)
        .taskifyFloatingShadow()
        .onExitCommand(perform: handleDismiss)
        .task {
            focusedField = .title
        }
    }

    private var actionBar: some View {
        let isEnabled = draft.canSubmit && !isSubmitting

        return HStack(spacing: TaskifyTheme.Spacing.sm) {
            Button(action: handleDismiss) {
                HStack(spacing: 6) {
                    Text("Cancel")
                        .font(TaskifyTheme.Typography.callout.weight(.medium))
                        .foregroundStyle(
                            isCancelHovered
                                ? TaskifyTheme.Colors.textPrimary
                                : TaskifyTheme.Colors.textSecondary
                        )

                    KeycapView("Esc")
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isCancelHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isCancelHovered = hovering
                }
            }
            .accessibilityLabel("Cancel")
            .accessibilityHint("Shortcut Escape")

            Spacer(minLength: TaskifyTheme.Spacing.sm)

            HStack(spacing: TaskifyTheme.Spacing.xs) {
                KeycapView("⌘↩")
                    .opacity(isEnabled ? 1.0 : 0.55)

                Button(action: submitIfValid) {
                    Text(isSubmitting ? "Adding…" : "Add Task")
                        .font(TaskifyTheme.Typography.callout.weight(.semibold))
                        .foregroundStyle(
                            isEnabled
                                ? TaskifyTheme.Colors.accentButtonText
                                : TaskifyTheme.Colors.textTertiary
                        )
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6.5)
                        .background(
                            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                                .fill(addButtonBackground(isEnabled: isEnabled))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                                .strokeBorder(
                                    isEnabled ? Color.clear : TaskifyTheme.Colors.hairline,
                                    lineWidth: 1
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!isEnabled)
                .onHover { hovering in
                    withAnimation(TaskifyTheme.Animation.quick) {
                        isAddHovered = hovering
                    }
                }
                .accessibilityLabel("Add Task")
                .accessibilityHint("Shortcut Command Return")
            }
            .animation(TaskifyTheme.Animation.quick, value: isEnabled)
        }
        .padding(.leading, 13)
        .padding(.trailing, 20)
        .padding(.vertical, 11)
        .background(TaskifyTheme.Colors.inspector.opacity(0.55))
    }

    private func addButtonBackground(isEnabled: Bool) -> Color {
        guard isEnabled else { return TaskifyTheme.Colors.subtleFill }
        return isAddHovered ? TaskifyTheme.Colors.accentHover : TaskifyTheme.Colors.accent
    }

    private func handleDismiss() {
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }

    private var dueDateRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            metadataLabel("Due", systemImage: "calendar")

            HStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                ForEach(QuickAddDuePreset.allCases) { preset in
                    TaskifyChip(
                        title: preset.title,
                        isSelected: draft.duePreset == preset,
                        tone: preset == .none ? .neutral : .accent
                    ) {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            if preset == .custom {
                                if draft.duePreset == .custom {
                                    isDatePickerExpanded.toggle()
                                } else {
                                    draft.duePreset = .custom
                                    isDatePickerExpanded = true
                                }
                            } else {
                                draft.duePreset = preset
                                isDatePickerExpanded = false
                            }
                        }
                    }
                }
            }
        }
    }

    private var customDateRow: some View {
        let formattedDue = DueDateFormatter.format(
            draft.customDueDate,
            relativeTo: referenceDate,
            calendar: calendar,
            locale: locale
        )

        return TaskifyDatePicker(
            selection: $draft.customDueDate,
            isExpanded: $isDatePickerExpanded,
            referenceDate: referenceDate,
            calendar: calendar,
            locale: locale,
            style: .recessed,
            accessibilityLabel: "Due date"
        ) {
            if formattedDue.displayStyle != .inlinePlain {
                DueDatePill(formatted: formattedDue, showsIcon: false)
            }
        }
        .padding(.leading, 72)
    }

    private var priorityRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            metadataLabel("Priority", systemImage: "flag")

            HStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                ForEach(TaskPriority.allCases, id: \.self) { priority in
                    TaskifyChip(
                        title: priority.displayTitle,
                        isSelected: draft.priority == priority,
                        tone: .forPriority(priority),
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
                handleDismiss()
            } catch {
                isSubmitting = false
                errorMessage = "Could not save task. Please try again."
            }
        }
    }
}
