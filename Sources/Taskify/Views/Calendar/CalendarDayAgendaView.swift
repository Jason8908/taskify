import Foundation
import SwiftUI

struct CalendarDayAgendaView: View {
    @Bindable var viewModel: CalendarViewModel
    let referenceDate: Date
    let calendar: Calendar
    let locale: Locale
    let isQuickAddFocused: FocusState<Bool>.Binding
    var isStacked: Bool = false
    var onRequestNewReminder: ((Date?) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var isNewReminderHovered = false

    private var summary: CalendarDaySummary {
        viewModel.selectedDaySummary
    }

    private var unfinishedTasks: [TaskItem] {
        summary.tasks.filter { $0.status != .done }
    }

    private var completedTasks: [TaskItem] {
        summary.tasks.filter { $0.status == .done }
    }

    private var isSelectedDatePast: Bool {
        calendar.startOfDay(for: viewModel.selectedDate) < calendar.startOfDay(for: referenceDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar

            TaskifyHairline()

            VStack(alignment: .leading, spacing: 6) {
                quickAddBar

                if !isStacked, let onRequestNewReminder {
                    newReminderTrigger {
                        onRequestNewReminder(viewModel.selectedDate)
                    }
                }

                if let errorMessage = viewModel.errorMessage {
                    errorStrip(errorMessage)
                }
            }
            .padding(.horizontal, isStacked ? 14 : TaskifyTheme.Spacing.sm)
            .padding(.top, isStacked ? 8 : TaskifyTheme.Spacing.sm)
            .padding(.bottom, isStacked ? 6 : TaskifyTheme.Spacing.xs + 2)

            if summary.isEmpty {
                emptyDayState
            } else {
                agendaScrollView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.inspector)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(alignment: .center, spacing: TaskifyTheme.Spacing.xs) {
            if viewModel.isTodaySelected {
                Circle()
                    .fill(TaskifyTheme.Colors.accent)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
            }

            Text(viewModel.formattedSelectedDayHeading(locale: locale))
                .font(
                    isStacked
                        ? Font.system(size: 13.5, weight: .semibold, design: .default)
                        : TaskifyTheme.Typography.sectionTitle
                )
                .tracking(TaskifyTheme.Tracking.snug)
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            if isStacked {
                if summary.totalItemCount > 0 {
                    itemCountBadge
                }

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                if let onRequestNewReminder {
                    newReminderTrigger {
                        onRequestNewReminder(viewModel.selectedDate)
                    }
                }
            } else {
                Spacer(minLength: TaskifyTheme.Spacing.xs)

                if summary.totalItemCount > 0 {
                    itemCountBadge
                }
            }
        }
        .padding(.horizontal, isStacked ? 16 : 18)
        .frame(height: isStacked ? 42 : 72, alignment: .center)
    }

    private var itemCountBadge: some View {
        Text("\(summary.totalItemCount)")
            .font(TaskifyTheme.Typography.sidebarBadge)
            .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(TaskifyTheme.Colors.subtleFill)
            )
            .accessibilityLabel("\(summary.totalItemCount) items")
    }

    // MARK: - Quick Add

    private var quickAddBar: some View {
        let canSubmit = !viewModel.quickAddTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let shortDate = viewModel.formattedSelectedDayShort(locale: locale)
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)

        return HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    isQuickAddFocused.wrappedValue
                        ? TaskifyTheme.Colors.accent
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)

            TextField(
                "Add task for \(shortDate)",
                text: $viewModel.quickAddTitle,
                prompt: Text("Add task for \(shortDate)…")
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.callout)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .focused(isQuickAddFocused)
            .onSubmit {
                submitQuickAdd()
            }
            .accessibilityLabel("Add task for \(shortDate)")

            if canSubmit {
                Button("Add") {
                    submitQuickAdd()
                }
                .buttonStyle(.plain)
                .font(TaskifyTheme.Typography.caption.weight(.medium))
                .foregroundStyle(TaskifyTheme.Colors.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(TaskifyTheme.Colors.accentFill)
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, isStacked ? 6.5 : 7.5)
        .background(
            shape
                .fill(quickAddBackground)
        )
        .overlay(
            shape
                .strokeBorder(quickAddBorder, lineWidth: 1)
        )
        .animation(TaskifyTheme.Animation.quick, value: isQuickAddFocused.wrappedValue)
        .animation(TaskifyTheme.Animation.quick, value: canSubmit)
    }

    private var quickAddBackground: Color {
        if isQuickAddFocused.wrappedValue {
            return TaskifyTheme.Colors.elevatedSurface
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.canvas
            : TaskifyTheme.Colors.elevatedSurface
    }

    private var quickAddBorder: Color {
        if isQuickAddFocused.wrappedValue {
            return TaskifyTheme.Colors.accent.opacity(0.50)
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }

    private func errorStrip(_ message: String) -> some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 12, weight: .medium))

            Text(message)
                .font(TaskifyTheme.Typography.caption)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .foregroundStyle(TaskifyTheme.Colors.overdue)
        .padding(.horizontal, TaskifyTheme.Spacing.xs + 2)
        .padding(.vertical, TaskifyTheme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(TaskifyTheme.Colors.overdueFill)
        )
    }

    // MARK: - Agenda List

    private var agendaScrollView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: isStacked ? TaskifyTheme.Spacing.sm : TaskifyTheme.Spacing.md) {
                if !unfinishedTasks.isEmpty {
                    agendaSection(
                        title: isSelectedDatePast ? "Overdue" : "Tasks",
                        count: unfinishedTasks.count,
                        titleColor: isSelectedDatePast
                            ? TaskifyTheme.Colors.overdue
                            : TaskifyTheme.Colors.textSecondary,
                        countColor: isSelectedDatePast
                            ? TaskifyTheme.Colors.overdue.opacity(0.75)
                            : TaskifyTheme.Colors.textTertiary
                    ) {
                        taskRows(unfinishedTasks)
                    }
                }

                if !summary.reminders.isEmpty {
                    agendaSection(
                        title: "Reminders",
                        count: summary.reminders.count
                    ) {
                        reminderRows(summary.reminders)
                    }
                }

                if !completedTasks.isEmpty {
                    VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
                        if !unfinishedTasks.isEmpty || !summary.reminders.isEmpty {
                            TaskifyHairline()
                                .padding(.horizontal, TaskifyTheme.Spacing.xs)
                                .padding(.bottom, 2)
                        }

                        agendaSection(
                            title: "Completed",
                            count: completedTasks.count
                        ) {
                            taskRows(completedTasks)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, isStacked ? 4 : TaskifyTheme.Spacing.xs)
            .padding(.bottom, isStacked ? TaskifyTheme.Spacing.md : TaskifyTheme.Spacing.xl)
        }
    }

    private func agendaSection<Content: View>(
        title: String,
        count: Int,
        titleColor: Color = TaskifyTheme.Colors.textSecondary,
        countColor: Color = TaskifyTheme.Colors.textTertiary,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(TaskifyTheme.Typography.caption.weight(.semibold))
                    .foregroundStyle(titleColor)

                Text("\(count)")
                    .font(TaskifyTheme.Typography.monoMeta)
                    .foregroundStyle(countColor)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            content()
        }
    }

    private func taskRows(_ tasks: [TaskItem]) -> some View {
        LazyVStack(spacing: 2) {
            ForEach(tasks) { task in
                TaskRowView(
                    task: task,
                    isSelected: viewModel.selectedTaskId == task.id,
                    showsDueDate: false,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale,
                    onSelect: {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            viewModel.selectTask(task.id)
                        }
                    },
                    onToggleCompletion: {
                        Task { await viewModel.toggleCompletion(for: task) }
                    },
                    onSetStatus: { status in
                        Task { await viewModel.setStatus(status, for: task.id) }
                    },
                    onDelete: {
                        Task { await viewModel.deleteTask(id: task.id) }
                    }
                )
            }
        }
    }

    private func newReminderTrigger(action: @escaping () -> Void) -> some View {
        let shortDate = viewModel.formattedSelectedDayShort(locale: locale)

        return Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(TaskifyTheme.Colors.todayText)
                    .accessibilityHidden(true)

                Text("Reminder")
                    .font(TaskifyTheme.Typography.caption.weight(.medium))
                    .foregroundStyle(
                        isNewReminderHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textSecondary
                    )
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(isNewReminderHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isNewReminderHovered = hovering
            }
        }
        .help("New reminder for \(shortDate) (⇧⌘R)")
        .accessibilityLabel("New reminder for \(shortDate)")
    }

    private func reminderRows(_ reminders: [Reminder]) -> some View {
        LazyVStack(spacing: 2) {
            ForEach(reminders) { reminder in
                ReminderRowView(
                    reminder: reminder,
                    linkedTaskTitle: viewModel.linkedTaskTitle(for: reminder),
                    isCompact: true,
                    calendar: calendar,
                    locale: locale,
                    onSnooze: { preset in
                        Task { await viewModel.snoozeReminder(id: reminder.id, preset: preset) }
                    },
                    onDismiss: {
                        Task { await viewModel.dismissReminder(id: reminder.id) }
                    }
                )
            }
        }
    }

    // MARK: - Empty Day State

    @ViewBuilder
    private var emptyDayState: some View {
        let shortDate = viewModel.formattedSelectedDayShort(locale: locale)

        if isStacked {
            HStack(alignment: .center, spacing: TaskifyTheme.Spacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(TaskifyTheme.Colors.calendarFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                .strokeBorder(TaskifyTheme.Colors.calendarBorder, lineWidth: 1)
                        )
                        .frame(width: 32, height: 32)

                    Image(systemName: AppSection.calendar.systemImage)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(TaskifyTheme.Colors.calendar)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("No deadlines")
                        .font(TaskifyTheme.Typography.callout.weight(.semibold))
                        .tracking(TaskifyTheme.Tracking.snug)
                        .foregroundStyle(TaskifyTheme.Colors.textPrimary)

                    Text("Nothing scheduled for \(shortDate). Use quick-add above to place a task on this day.")
                        .font(TaskifyTheme.Typography.caption)
                        .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, TaskifyTheme.Spacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        } else {
            VStack(spacing: 0) {
                Spacer(minLength: TaskifyTheme.Spacing.lg)

                VStack(spacing: TaskifyTheme.Spacing.sm) {
                    ZStack {
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                            .fill(TaskifyTheme.Colors.calendarFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                                    .strokeBorder(TaskifyTheme.Colors.calendarBorder, lineWidth: 1)
                            )
                            .frame(width: 40, height: 40)

                        Image(systemName: AppSection.calendar.systemImage)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(TaskifyTheme.Colors.calendar)
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 4) {
                        Text("No deadlines")
                            .font(TaskifyTheme.Typography.sectionTitle)
                            .tracking(TaskifyTheme.Tracking.snug)
                            .foregroundStyle(TaskifyTheme.Colors.textPrimary)

                        Text("Nothing scheduled for \(shortDate). Use quick-add above to place a task on this day.")
                            .font(TaskifyTheme.Typography.caption)
                            .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                    }
                }
                .frame(maxWidth: 230)
                .padding(.horizontal, TaskifyTheme.Spacing.md)

                Spacer(minLength: TaskifyTheme.Spacing.xxl)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func submitQuickAdd() {
        Task {
            await viewModel.submitQuickAdd()
        }
    }
}
