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
                    TaskifyChip(
                        title: preset.title,
                        isSelected: draft.duePreset == preset,
                        tone: preset == .none ? .neutral : .accent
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
                dismiss()
            } catch {
                isSubmitting = false
                errorMessage = "Could not save task. Please try again."
            }
        }
    }
}
