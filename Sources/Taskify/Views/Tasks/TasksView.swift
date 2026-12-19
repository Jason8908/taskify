import SwiftUI

struct TasksSectionView: View {
    @Environment(\.appDatabase) private var database
    @ViewState private var viewModel: TasksViewModel?

    var body: some View {
        Group {
            if let viewModel {
                TasksView(viewModel: viewModel)
            } else if database == nil {
                EmptyStateView(
                    systemImage: AppSection.tasks.systemImage,
                    title: "Tasks unavailable",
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
                let model = TasksViewModel(
                    store: database.tasks,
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

struct TasksView: View {
    @Bindable var viewModel: TasksViewModel
    var referenceDate: Date
    var calendar: Calendar
    var locale: Locale
    var initiallyExpandedAddReminder: Bool

    @Environment(\.taskifyModalPresented) private var isModalPresented
    @FocusState private var isQuickAddFocused: Bool

    init(
        viewModel: TasksViewModel,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        initiallyExpandedAddReminder: Bool = false
    ) {
        self.viewModel = viewModel
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.initiallyExpandedAddReminder = initiallyExpandedAddReminder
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
                        },
                        initiallyExpandedAddReminder: initiallyExpandedAddReminder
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
        let isCompactHeader = columnWidth < 360

        return VStack(spacing: 0) {
            VStack(spacing: TaskifyTheme.Spacing.md) {
                SectionHeaderView(
                    AppSection.tasks.title,
                    count: viewModel.currentFilterCount > 0 ? viewModel.currentFilterCount : nil
                ) {
                    TaskFilterSegmentedControl(
                        selection: $viewModel.filter,
                        isCompact: isCompactHeader
                    )
                }

                quickAddBar

                if let errorMessage = viewModel.errorMessage {
                    errorStrip(errorMessage)
                }
            }
            .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, hPadding)
            .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
            .padding(.bottom, TaskifyTheme.Spacing.sm)

            if viewModel.filteredTasks.isEmpty {
                emptyStateContainer
            } else {
                taskList(horizontalPadding: hPadding)
            }
        }
    }

    private var quickAddBar: some View {
        let canSubmit = !viewModel.quickAddTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isQuickAddFocused ? TaskifyTheme.Colors.accent : TaskifyTheme.Colors.textTertiary)
                .frame(width: 22, height: 22)

            TextField(
                "Add a task",
                text: $viewModel.quickAddTitle,
                prompt: Text("Add a task…").foregroundStyle(TaskifyTheme.Colors.textTertiary)
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.body)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .focused($isQuickAddFocused)
            .onSubmit {
                submitQuickAdd()
            }
            .accessibilityLabel("Add a task")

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

    private func taskList(horizontalPadding: CGFloat) -> some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(viewModel.filteredTasks) { task in
                    TaskRowView(
                        task: task,
                        isSelected: viewModel.selectedTaskId == task.id,
                        referenceDate: referenceDate,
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
            .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .padding(.top, TaskifyTheme.Spacing.xxs)
            .padding(.bottom, TaskifyTheme.Spacing.xl)
            .frame(maxWidth: .infinity)
        }
    }

    private var emptyStateContainer: some View {
        VStack(spacing: 0) {
            Spacer(minLength: TaskifyTheme.Spacing.lg)
            emptyState
            Spacer(minLength: TaskifyTheme.Spacing.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var emptyState: some View {
        switch viewModel.filter {
        case .active:
            if viewModel.completedCount > 0 {
                EmptyStateView(
                    systemImage: "checkmark.circle",
                    title: "All caught up",
                    message: "Every task is complete. Add a new one above anytime."
                )
            } else {
                EmptyStateView(
                    systemImage: AppSection.tasks.systemImage,
                    title: "No active tasks",
                    message: "Add a task above or press ⌘N to capture what's next."
                )
            }

        case .completed:
            EmptyStateView(
                systemImage: "checkmark.circle",
                title: "No completed tasks",
                message: "Tasks you finish will appear here."
            )

        case .all:
            EmptyStateView(
                systemImage: AppSection.tasks.systemImage,
                title: "No tasks yet",
                message: "Add your first task above or press ⌘N to get started."
            )
        }
    }

    private func submitQuickAdd() {
        Task {
            await viewModel.addQuickTask()
        }
    }
}

// MARK: - Quiet Segmented Filter

private struct TaskFilterSegmentedControl: View {
    @Binding var selection: TaskFilter
    var isCompact: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var pillNamespace
    @ViewState private var hoveredFilter: TaskFilter?

    var body: some View {
        HStack(spacing: 1) {
            ForEach(TaskFilter.allCases) { filter in
                let isSelected = selection == filter
                let isHovered = hoveredFilter == filter

                Button {
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        selection = filter
                    }
                } label: {
                    Text(filter.title)
                        .font(TaskifyTheme.Typography.caption.weight(isSelected ? .medium : .regular))
                        .foregroundStyle(isSelected ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textSecondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, isCompact ? 6.5 : 8)
                        .padding(.vertical, 4)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                    .fill(TaskifyTheme.Colors.elevatedSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                            .strokeBorder(TaskifyTheme.Colors.subtleBorder, lineWidth: 0.75)
                                    )
                                    .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.small)
                                    .shadow(
                                        color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                                        radius: TaskifyTheme.Elevation.subtle.radius,
                                        y: TaskifyTheme.Elevation.subtle.y
                                    )
                                    .matchedGeometryEffect(id: "selectedFilter", in: pillNamespace)
                            } else if isHovered {
                                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                    .fill(TaskifyTheme.Colors.hoverFill.opacity(0.7))
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(TaskifyTheme.Animation.quick) {
                        hoveredFilter = hovering ? filter : (hoveredFilter == filter ? nil : hoveredFilter)
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .fill(TaskifyTheme.Colors.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
                .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 0.75)
        )
        .fixedSize(horizontal: true, vertical: true)
    }
}
