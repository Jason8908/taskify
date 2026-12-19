import Foundation
import SwiftUI

struct QuickAddReminderModal: View {
    @Environment(\.appDatabase) private var database
    @Environment(\.reminderCoordinator) private var reminderCoordinator
    @Environment(\.dismiss) private var dismiss

    private let providedLinkedTaskTitle: String?
    private let referenceDate: Date
    private let calendar: Calendar
    private let locale: Locale
    private let onDismiss: (() -> Void)?

    @ViewState private var draft: QuickAddReminderDraft
    @ViewState private var resolvedLinkedTaskTitle: String?
    @ViewState private var isSubmitting = false
    @ViewState private var errorMessage: String?
    @ViewState private var isCancelHovered = false
    @ViewState private var isAddHovered = false
    @ViewState private var isUnlinkHovered = false
    @FocusState private var isTitleFocused: Bool

    init(
        initialDraft: QuickAddReminderDraft = QuickAddReminderDraft(),
        linkedTaskTitle: String? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        onDismiss: (() -> Void)? = nil
    ) {
        _draft = ViewState(wrappedValue: initialDraft)
        _resolvedLinkedTaskTitle = ViewState(wrappedValue: linkedTaskTitle)
        self.providedLinkedTaskTitle = linkedTaskTitle
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.onDismiss = onDismiss
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.sheet, style: .continuous)
    }

    private var displayedLinkedTaskTitle: String? {
        guard draft.taskId != nil else { return nil }
        let title = (resolvedLinkedTaskTitle ?? providedLinkedTaskTitle)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let title, !title.isEmpty else { return nil }
        return title
    }

    private var scheduledDate: Date {
        draft.resolvedRemindAt(relativeTo: referenceDate, calendar: calendar)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(TaskifyTheme.Colors.todayFill)
                            .frame(width: 26, height: 26)

                        Image(systemName: "bell")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(TaskifyTheme.Colors.todayText)
                    }
                    .accessibilityHidden(true)

                    TextField(
                        "Reminder title",
                        text: $draft.title,
                        prompt: Text("New reminder").foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.75))
                    )
                    .textFieldStyle(.plain)
                    .font(TaskifyTheme.Typography.sheetInputTitle)
                    .tracking(TaskifyTheme.Tracking.snug)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .focused($isTitleFocused)
                    .onSubmit {
                        submitIfValid()
                    }
                    .accessibilityLabel("Reminder title")
                }

                if let linkedTitle = displayedLinkedTaskTitle {
                    linkedTaskPill(linkedTitle)
                        .padding(.leading, 36)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, TaskifyTheme.Spacing.md)

            VStack(alignment: .leading, spacing: 10) {
                presetRow

                if draft.preset == .custom {
                    customDateRow
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    scheduledPreviewRow
                        .transition(.opacity)
                }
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
            isTitleFocused = true
            if resolvedLinkedTaskTitle == nil, let taskId = draft.taskId, let database {
                if let task = try? await database.tasks.fetch(id: taskId) {
                    resolvedLinkedTaskTitle = task.title
                }
            }
        }
    }

    // MARK: - Linked Task Pill

    private func linkedTaskPill(_ title: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: "link")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                .accessibilityHidden(true)

            Text(title)
                .font(TaskifyTheme.Typography.caption)
                .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)

            Button {
                withAnimation(TaskifyTheme.Animation.quick) {
                    draft.taskId = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(
                        isUnlinkHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textTertiary
                    )
                    .frame(width: 14, height: 14)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isUnlinkHovered = hovering
                }
            }
            .help("Remove task link")
            .accessibilityLabel("Remove link to \(title)")
        }
        .padding(.leading, 8)
        .padding(.trailing, 5)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(TaskifyTheme.Colors.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 0.75)
        )
    }

    // MARK: - Schedule Controls

    private var presetRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            metadataLabel("When", systemImage: "clock")

            HStack(spacing: TaskifyTheme.Spacing.xxs + 2) {
                ForEach(QuickAddReminderPreset.allCases) { preset in
                    TaskifyChip(
                        title: preset.title,
                        isSelected: draft.preset == preset,
                        tone: .accent
                    ) {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            if preset == .custom && draft.preset != .custom {
                                draft.customDate = draft.resolvedRemindAt(
                                    relativeTo: referenceDate,
                                    calendar: calendar
                                )
                            }
                            draft.preset = preset
                        }
                    }
                }
            }
        }
    }

    private var scheduledPreviewRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "bell")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(TaskifyTheme.Colors.todayText)
                .accessibilityHidden(true)

            Text(formattedScheduledPreview)
                .font(TaskifyTheme.Typography.monoMeta)
                .foregroundStyle(TaskifyTheme.Colors.textSecondary)

            Spacer(minLength: 0)
        }
        .padding(.leading, 72)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Scheduled for \(formattedScheduledPreview)")
    }

    private var customDateRow: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.sm) {
            DatePicker(
                "Remind at",
                selection: $draft.customDate,
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .labelsHidden()

            HStack(spacing: 5) {
                Image(systemName: "bell")
                    .font(.system(size: 9.5, weight: .medium))
                    .accessibilityHidden(true)

                Text(formattedScheduledPreview)
                    .font(TaskifyTheme.Typography.monoMeta)
            }
            .foregroundStyle(TaskifyTheme.Colors.todayText)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(TaskifyTheme.Colors.todayFill)
            )
            .lineLimit(1)
            .fixedSize()

            Spacer(minLength: 0)
        }
        .padding(.leading, 72)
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

    private var formattedScheduledPreview: String {
        let dayLabel = DueDateFormatter.format(
            scheduledDate,
            relativeTo: referenceDate,
            calendar: calendar,
            locale: locale
        ).text
        let timeFormatter = DateFormatter()
        timeFormatter.calendar = calendar
        timeFormatter.timeZone = calendar.timeZone
        timeFormatter.locale = locale
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short
        return "\(dayLabel) · \(timeFormatter.string(from: scheduledDate))"
    }

    // MARK: - Action Bar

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
                    Text(isSubmitting ? "Adding…" : "Add Reminder")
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
                .accessibilityLabel("Add Reminder")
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
                try await snapshot.submit(
                    to: database.reminders,
                    coordinator: reminderCoordinator,
                    calendar: calendar
                )
                handleDismiss()
            } catch {
                isSubmitting = false
                errorMessage = "Could not save reminder. Please try again."
            }
        }
    }
}
