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
                let model = TasksViewModel(store: database.tasks)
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

    @FocusState private var isQuickAddFocused: Bool

    init(viewModel: TasksViewModel, referenceDate: Date = Date()) {
        self.viewModel = viewModel
        self.referenceDate = referenceDate
    }

    var body: some View {
        HStack(spacing: 0) {
            mainColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let selectedTask = viewModel.selectedTask {
                Rectangle()
                    .fill(TaskifyTheme.Colors.hairline)
                    .frame(width: 1)

                TaskDetailInspectorView(
                    task: selectedTask,
                    referenceDate: referenceDate,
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
                    onDelete: { id in
                        Task { await viewModel.deleteTask(id: id) }
                    },
                    onClose: {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            viewModel.clearSelection()
                        }
                    }
                )
                .frame(width: 304)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .animation(TaskifyTheme.Animation.smooth, value: viewModel.selectedTask != nil)
        .onKeyPress(.escape) {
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

    private var horizontalPadding: CGFloat {
        viewModel.selectedTask != nil
            ? 20
            : TaskifyTheme.Layout.contentHorizontalPadding
    }

    private var mainColumn: some View {
        VStack(spacing: 0) {
            VStack(spacing: TaskifyTheme.Spacing.md) {
                SectionHeaderView(
                    AppSection.tasks.title,
                    count: viewModel.currentFilterCount > 0 ? viewModel.currentFilterCount : nil
                ) {
                    TaskFilterSegmentedControl(selection: $viewModel.filter)
                }

                quickAddBar

                if let errorMessage = viewModel.errorMessage {
                    errorStrip(errorMessage)
                }
            }
            .frame(maxWidth: TaskifyTheme.Layout.contentMaxWidth, alignment: .leading)
            .padding(.horizontal, horizontalPadding)
            .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
            .padding(.bottom, TaskifyTheme.Spacing.sm)

            if viewModel.filteredTasks.isEmpty {
                emptyStateContainer
            } else {
                taskList
            }
        }
    }

    private var quickAddBar: some View {
        let canSubmit = !viewModel.quickAddTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isQuickAddFocused ? Color.accentColor : TaskifyTheme.Colors.textTertiary)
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
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(TaskifyTheme.Colors.todayFill)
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
                        ? Color.accentColor.opacity(0.45)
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

    private var taskList: some View {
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
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                    .fill(selectedFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                            .strokeBorder(selectedBorder, lineWidth: 0.75)
                                    )
                                    .shadow(
                                        color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.06),
                                        radius: 1.5,
                                        y: 0.5
                                    )
                                    .matchedGeometryEffect(id: "selectedFilter", in: pillNamespace)
                            } else if isHovered {
                                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                    .fill(Color.primary.opacity(0.04))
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
                .strokeBorder(TaskifyTheme.Colors.subtleBorder.opacity(0.6), lineWidth: 0.75)
        )
        .fixedSize(horizontal: true, vertical: true)
    }

    private var selectedFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.11) : TaskifyTheme.Colors.surface
    }

    private var selectedBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.1) : TaskifyTheme.Colors.subtleBorder
    }
}
