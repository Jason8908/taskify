import Foundation
import SwiftUI

struct TodaySectionView: View {
    var onRequestNewReminder: ((Date?) -> Void)? = nil

    @Environment(\.appDatabase) private var database
    @ViewState private var viewModel: TodayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                TodayView(
                    viewModel: viewModel,
                    onRequestNewReminder: onRequestNewReminder
                )
            } else if database == nil {
                EmptyStateView(
                    systemImage: AppSection.today.systemImage,
                    title: "Today unavailable",
                    message: "The local database could not be opened."
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TaskifyTheme.Colors.canvas)
            } else {
                TaskifyTheme.Colors.canvas
            }
        }
        .onAppear {
            guard let database else { return }
            if viewModel == nil {
                let model = TodayViewModel(
                    taskStore: database.tasks,
                    reminderStore: database.reminders
                )
                model.startObserving()
                viewModel = model
            } else {
                viewModel?.startObserving()
            }
        }
        .onDisappear {
            viewModel?.stopObserving()
        }
    }
}

struct TodayView: View {
    @Bindable var viewModel: TodayViewModel
    var referenceDate: Date
    var calendar: Calendar
    var locale: Locale
    var onRequestNewReminder: ((Date?) -> Void)?

    @Environment(\.taskifyModalPresented) private var isModalPresented
    @ViewState private var isCompletedExpanded: Bool
    @ViewState private var isCompletedHeaderHovered = false
    @ViewState private var isNewReminderHovered = false
    @FocusState private var isQuickAddFocused: Bool

    init(
        viewModel: TodayViewModel,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        initiallyShowsCompleted: Bool = false,
        onRequestNewReminder: ((Date?) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.onRequestNewReminder = onRequestNewReminder
        _isCompletedExpanded = ViewState(wrappedValue: initiallyShowsCompleted)
    }

    var body: some View {
        GeometryReader { proxy in
            let inspectorWidth = resolvedInspectorWidth(for: proxy.size.width)
            let mainColumnWidth = viewModel.selectedTask != nil
                ? max(0, proxy.size.width - inspectorWidth - 1)
                : proxy.size.width

            HStack(spacing: 0) {
                mainColumn(columnWidth: mainColumnWidth)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let selectedTask = viewModel.selectedTask {
                    TaskifyHairline(.vertical)

                    TaskDetailInspectorView(
                        task: selectedTask,
                        referenceDate: referenceDate,
                        calendar: calendar,
                        locale: locale,
                        reminders: viewModel.activeReminders(for: selectedTask.id),
                        allowsEscapeShortcut: !isQuickAddFocused,
                        onUpdateTitle: { title, id in
                            Task { await viewModel.updateTitle(title, for: id) }
                        },
                        onUpdateDetails: { details, id in
                            Task { await viewModel.updateDetails(details, for: id) }
                        },
                        onSetStatus: { status, id in
                            Task { await viewModel.setStatus(status, for: id) }
                        },
                        onSetPriority: { priority, id in
                            Task { await viewModel.updatePriority(priority, for: id) }
                        },
                        onUpdateDueDate: { date, id in
                            Task { await viewModel.updateDueDate(date, for: id) }
                        },
                        onApplyDuePreset: { preset, id in
                            Task { await viewModel.applyDuePreset(preset, for: id) }
                        },
                        onAddReminder: { taskId, remindAt in
                            Task { await viewModel.addReminder(for: taskId, remindAt: remindAt) }
                        },
                        onSnoozeReminder: { reminderId, preset in
                            Task { await viewModel.snoozeReminder(id: reminderId, preset: preset) }
                        },
                        onDismissReminder: { reminderId in
                            Task { await viewModel.dismissReminder(id: reminderId) }
                        },
                        onDeleteReminder: { reminderId in
                            Task { await viewModel.deleteReminder(id: reminderId) }
                        },
                        onDelete: { id in
                            Task { await viewModel.deleteTask(id: id) }
                        },
                        onClose: {
                            withAnimation(TaskifyTheme.Animation.smooth) {
                                viewModel.clearSelection()
                            }
                        }
                    )
                    .frame(width: inspectorWidth)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .animation(TaskifyTheme.Animation.smooth, value: viewModel.selectedTask != nil)
        .onKeyPress(.escape) {
            guard !isModalPresented else { return .ignored }
            if isQuickAddFocused {
                isQuickAddFocused = false
                return .handled
            }
            if viewModel.selectedTask != nil {
                withAnimation(TaskifyTheme.Animation.smooth) {
                    viewModel.clearSelection()
                }
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - Main Column

    private func resolvedInspectorWidth(for totalWidth: CGFloat) -> CGFloat {
        guard totalWidth > 0 else { return 304 }
        return min(304, max(258, totalWidth * 0.45))
    }

    private func horizontalPadding(for columnWidth: CGFloat) -> CGFloat {
        if columnWidth < 360 {
            return 16
        }
        return viewModel.selectedTask != nil
            ? 20
            : TaskifyTheme.Layout.contentHorizontalPadding
    }

    private func mainColumn(columnWidth: CGFloat) -> some View {
        let hPadding = horizontalPadding(for: columnWidth)

        return VStack(spacing: 0) {
            VStack(spacing: TaskifyTheme.Spacing.md) {
                VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.sm) {
                    SectionHeaderView(
                        AppSection.today.title,
                        subtitle: viewModel.formattedDateSubtitle(locale: locale),
                        count: viewModel.remainingItemCount > 0 ? viewModel.remainingItemCount : nil,
                        showsDivider: !viewModel.progress.isVisible
                    ) {
                        if let onRequestNewReminder {
                            newReminderButton {
                                onRequestNewReminder(nil)
                            }
                        }
                    }

                    if viewModel.progress.isVisible {
                        dailyProgressBar(viewModel.progress)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .animation(TaskifyTheme.Animation.smooth, value: viewModel.progress.isVisible)

                quickAddBar

                if let errorMessage = viewModel.errorMessage {
                    errorStrip(errorMessage)
                }
            }
            .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, hPadding)
            .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
            .padding(.bottom, TaskifyTheme.Spacing.sm)

            if viewModel.isAgendaClear && viewModel.completedTodayTasks.isEmpty {
                emptyStateContainer
            } else {
                agendaScrollView(horizontalPadding: hPadding)
            }
        }
    }

    private func dailyProgressBar(_ progress: TodayProgress) -> some View {
        let fillColor = progress.isComplete
            ? TaskifyTheme.Colors.done
            : TaskifyTheme.Colors.accent

        return HStack(spacing: TaskifyTheme.Spacing.sm) {
            GeometryReader { proxy in
                let trackWidth = proxy.size.width
                let barHeight: CGFloat = 4
                let fillWidth: CGFloat = progress.fraction > 0
                    ? max(barHeight, trackWidth * progress.fraction)
                    : 0

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(TaskifyTheme.Colors.progressTrack)

                    if fillWidth > 0 {
                        Capsule()
                            .fill(fillColor)
                            .frame(width: min(trackWidth, fillWidth))
                    }
                }
            }
            .frame(height: 4)

            Text(progress.label)
                .font(TaskifyTheme.Typography.monoMeta)
                .foregroundStyle(
                    progress.isComplete
                        ? TaskifyTheme.Colors.done
                        : TaskifyTheme.Colors.textTertiary
                )
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.bottom, 2)
        .animation(TaskifyTheme.Animation.smooth, value: progress.fraction)
        .animation(TaskifyTheme.Animation.smooth, value: progress.isComplete)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily progress")
        .accessibilityValue("\(progress.label), \(Int((progress.fraction * 100).rounded())) percent")
    }

    private var quickAddBar: some View {
        let canSubmit = !viewModel.quickAddTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isQuickAddFocused ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                .frame(width: 22, height: 22)

            TextField(
                "Add a task for today",
                text: $viewModel.quickAddTitle,
                prompt: Text("Add a task for today…").foregroundStyle(TaskifyTheme.Colors.textTertiary)
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.body)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .focused($isQuickAddFocused)
            .onSubmit {
                submitQuickAdd()
            }
            .accessibilityLabel("Add a task for today")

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
        .padding(.horizontal, TaskifyTheme.Spacing.sm)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .fill(isQuickAddFocused ? TaskifyTheme.Colors.surface : TaskifyTheme.Colors.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .strokeBorder(
                    isQuickAddFocused
                        ? TaskifyTheme.Colors.accent.opacity(0.45)
                        : TaskifyTheme.Colors.subtleBorder.opacity(0.7),
                    lineWidth: 1
                )
        )
        .animation(TaskifyTheme.Animation.quick, value: isQuickAddFocused)
        .animation(TaskifyTheme.Animation.quick, value: canSubmit)
    }

    private func errorStrip(_ message: String) -> some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 12, weight: .medium))

            Text(message)
                .font(TaskifyTheme.Typography.caption)

            Spacer(minLength: 0)
        }
        .foregroundStyle(TaskifyTheme.Colors.overdue)
        .padding(.horizontal, TaskifyTheme.Spacing.sm)
        .padding(.vertical, TaskifyTheme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(TaskifyTheme.Colors.overdueFill)
        )
    }

    // MARK: - Agenda Content

    private func agendaScrollView(horizontalPadding: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.md) {
                if viewModel.isAgendaClear {
                    allClearBanner
                } else {
                    if !viewModel.overdueTasks.isEmpty {
                        agendaSection(
                            title: "Overdue",
                            count: viewModel.overdueTasks.count,
                            titleColor: TaskifyTheme.Colors.overdue,
                            countColor: TaskifyTheme.Colors.overdue.opacity(0.7)
                        ) {
                            taskRows(viewModel.overdueTasks)
                        }
                    }

                    if !viewModel.dueTodayTasks.isEmpty {
                        agendaSection(
                            title: "Due Today",
                            count: viewModel.dueTodayTasks.count
                        ) {
                            taskRows(viewModel.dueTodayTasks)
                        }
                    }

                    if !viewModel.todayReminders.isEmpty {
                        agendaSection(
                            title: "Reminders",
                            count: viewModel.todayReminders.count
                        ) {
                            reminderRows(viewModel.todayReminders)
                        }
                    }
                }

                if !viewModel.completedTodayTasks.isEmpty {
                    completedSection
                }
            }
            .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .padding(.top, TaskifyTheme.Spacing.xs)
            .padding(.bottom, TaskifyTheme.Spacing.xl)
            .frame(maxWidth: .infinity)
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
            HStack(alignment: .firstTextBaseline, spacing: TaskifyTheme.Spacing.xs) {
                Text(title)
                    .font(TaskifyTheme.Typography.callout.weight(.semibold))
                    .foregroundStyle(titleColor)

                Text("\(count)")
                    .font(TaskifyTheme.Typography.numericCaption)
                    .foregroundStyle(countColor)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, TaskifyTheme.Spacing.sm)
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

    private func newReminderButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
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
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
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
        .help("New Reminder (⇧⌘R)")
        .accessibilityLabel("New Reminder")
    }

    private func reminderRows(_ reminders: [Reminder]) -> some View {
        LazyVStack(spacing: 2) {
            ForEach(reminders) { reminder in
                ReminderRowView(
                    reminder: reminder,
                    linkedTaskTitle: viewModel.linkedTaskTitle(for: reminder),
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

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xxs) {
            TaskifyHairline()
                .padding(.bottom, TaskifyTheme.Spacing.xs)

            Button {
                withAnimation(TaskifyTheme.Animation.smooth) {
                    isCompletedExpanded.toggle()
                }
            } label: {
                HStack(spacing: TaskifyTheme.Spacing.xs) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        .rotationEffect(.degrees(isCompletedExpanded ? 90 : 0))
                        .frame(width: 12, height: 12)

                    Text("Completed Today")
                        .font(TaskifyTheme.Typography.callout.weight(.semibold))
                        .foregroundStyle(
                            isCompletedHeaderHovered
                                ? TaskifyTheme.Colors.textPrimary
                                : TaskifyTheme.Colors.textSecondary
                        )

                    Text("\(viewModel.completedTodayTasks.count)")
                        .font(TaskifyTheme.Typography.numericCaption)
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, TaskifyTheme.Spacing.sm)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isCompletedHeaderHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isCompletedHeaderHovered = hovering
                }
            }
            .accessibilityLabel("Completed Today, \(viewModel.completedTodayTasks.count)")
            .accessibilityValue(isCompletedExpanded ? "Expanded" : "Collapsed")

            if isCompletedExpanded {
                taskRows(viewModel.completedTodayTasks)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Empty States

    private var emptyStateContainer: some View {
        VStack(spacing: 0) {
            Spacer(minLength: TaskifyTheme.Spacing.lg)
            EmptyStateView(
                systemImage: AppSection.today.systemImage,
                title: "Your day is clear",
                message: "Tasks due today, overdue items, and today's reminders will appear here."
            )
            Spacer(minLength: TaskifyTheme.Spacing.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var allClearBanner: some View {
        EmptyStateView(
            systemImage: "checkmark.circle",
            title: "All clear for today",
            message: "Everything on today's agenda is done. Add another task above anytime."
        )
        .frame(maxWidth: .infinity)
        .padding(.top, TaskifyTheme.Spacing.xl)
        .padding(.bottom, TaskifyTheme.Spacing.md)
    }

    private func submitQuickAdd() {
        Task {
            await viewModel.addQuickTask()
        }
    }
}
