import SwiftUI

struct TaskDetailInspectorView: View {
    let task: TaskItem
    var backTitle: String? = nil
    var referenceDate: Date = Date()
    var calendar: Calendar = .current
    let onUpdateTitle: (String, UUID) -> Void
    let onUpdateDetails: (String, UUID) -> Void
    let onSetStatus: (TaskStatus, UUID) -> Void
    let onSetPriority: (TaskPriority, UUID) -> Void
    let onUpdateDueDate: (Date?, UUID) -> Void
    let onApplyDuePreset: (TaskDuePreset, UUID) -> Void
    let onDelete: (UUID) -> Void
    let onClose: () -> Void

    @ViewState private var editingTaskId: UUID
    @ViewState private var draftTitle: String
    @ViewState private var draftDetails: String
    @ViewState private var lastSyncedTitle: String
    @ViewState private var lastSyncedDetails: String
    @ViewState private var titleSaveTask: Task<Void, Never>?
    @ViewState private var detailsSaveTask: Task<Void, Never>?
    @ViewState private var isShowingCustomDatePicker = false
    @ViewState private var customPickerDraftDate: Date
    @ViewState private var suppressFlushOnDisappear = false
    @ViewState private var isBackHovered = false
    @ViewState private var isCloseHovered = false
    @ViewState private var isDeleteHovered = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case title
        case details
    }

    init(
        task: TaskItem,
        backTitle: String? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        onUpdateTitle: @escaping (String, UUID) -> Void,
        onUpdateDetails: @escaping (String, UUID) -> Void,
        onSetStatus: @escaping (TaskStatus, UUID) -> Void,
        onSetPriority: @escaping (TaskPriority, UUID) -> Void,
        onUpdateDueDate: @escaping (Date?, UUID) -> Void,
        onApplyDuePreset: @escaping (TaskDuePreset, UUID) -> Void,
        onDelete: @escaping (UUID) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.task = task
        self.backTitle = backTitle
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.onUpdateTitle = onUpdateTitle
        self.onUpdateDetails = onUpdateDetails
        self.onSetStatus = onSetStatus
        self.onSetPriority = onSetPriority
        self.onUpdateDueDate = onUpdateDueDate
        self.onApplyDuePreset = onApplyDuePreset
        self.onDelete = onDelete
        self.onClose = onClose
        _editingTaskId = ViewState(wrappedValue: task.id)
        _draftTitle = ViewState(wrappedValue: task.title)
        _draftDetails = ViewState(wrappedValue: task.details)
        _lastSyncedTitle = ViewState(wrappedValue: task.title)
        _lastSyncedDetails = ViewState(wrappedValue: task.details)
        _customPickerDraftDate = ViewState(wrappedValue: task.dueAt ?? referenceDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar

            TaskifyHairline()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    editorBlock

                    TaskifyHairline()

                    statusSection

                    prioritySection

                    deadlineSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
            }

            TaskifyHairline()

            footerBar
        }
        .frame(maxHeight: .infinity)
        .background(TaskifyTheme.Colors.inspector)
        .onChange(of: draftTitle) { _, newValue in
            if newValue.contains(where: \.isNewline) {
                let sanitized = newValue
                    .components(separatedBy: .newlines)
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                draftTitle = sanitized
                flushTitle(for: editingTaskId, restoreIfBlank: true)
                focusedField = nil
                return
            }
            scheduleTitleSave()
        }
        .onChange(of: draftDetails) { _, _ in
            scheduleDetailsSave()
        }
        .onChange(of: focusedField) { oldValue, _ in
            if oldValue == .title {
                flushTitle(for: editingTaskId, restoreIfBlank: true)
            } else if oldValue == .details {
                flushDetails(for: editingTaskId)
            }
        }
        .onChange(of: task.id) { oldId, newId in
            flushPendingEdits(for: oldId, restoreBlankTitle: false)
            editingTaskId = newId
            draftTitle = task.title
            draftDetails = task.details
            lastSyncedTitle = task.title
            lastSyncedDetails = task.details
            customPickerDraftDate = task.dueAt ?? referenceDate
            isShowingCustomDatePicker = false
            suppressFlushOnDisappear = false
            focusedField = nil
        }
        .onChange(of: task.title) { _, newTitle in
            guard task.id == editingTaskId else { return }
            lastSyncedTitle = newTitle
            if focusedField != .title, titleSaveTask == nil, draftTitle != newTitle {
                draftTitle = newTitle
            }
        }
        .onChange(of: task.details) { _, newDetails in
            guard task.id == editingTaskId else { return }
            lastSyncedDetails = newDetails
            if focusedField != .details, detailsSaveTask == nil, draftDetails != newDetails {
                draftDetails = newDetails
            }
        }
        .onChange(of: task.dueAt) { _, newDueAt in
            if let newDueAt {
                customPickerDraftDate = newDueAt
            }
        }
        .onDisappear {
            guard !suppressFlushOnDisappear else {
                cancelPendingSaves()
                return
            }
            flushPendingEdits(for: editingTaskId, restoreBlankTitle: false)
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            if let backTitle, !backTitle.isEmpty {
                Button {
                    flushPendingEdits(for: editingTaskId, restoreBlankTitle: true)
                    onClose()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(backTitle)
                            .font(TaskifyTheme.Typography.callout.weight(.medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(
                        isBackHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textSecondary
                    )
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                            .fill(isBackHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(TaskifyTheme.Animation.quick) {
                        isBackHovered = hovering
                    }
                }
                .offset(x: -7)
                .help("Back to \(backTitle) (Esc)")
                .accessibilityLabel("Back to \(backTitle)")

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                TaskStatusBadge(status: task.status)
            } else {
                TaskStatusBadge(status: task.status)

                Spacer(minLength: TaskifyTheme.Spacing.xs)
            }

            Button {
                flushPendingEdits(for: editingTaskId, restoreBlankTitle: true)
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isCloseHovered ? TaskifyTheme.Colors.textPrimary : TaskifyTheme.Colors.textTertiary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                            .fill(isCloseHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isCloseHovered = hovering
                }
            }
            .help("Close Inspector (Esc)")
            .accessibilityLabel("Close Inspector")
        }
        .frame(minHeight: 31)
        .padding(.horizontal, 20)
        .padding(.top, TaskifyTheme.Layout.contentVerticalPadding)
        .padding(.bottom, TaskifyTheme.Spacing.md)
    }

    // MARK: - Title & Details

    private var editorBlock: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs + 2) {
            TextField(
                "Task title",
                text: $draftTitle,
                prompt: Text("Task title").foregroundStyle(TaskifyTheme.Colors.textTertiary),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.sectionTitle)
            .foregroundStyle(TaskifyTheme.Colors.textPrimary)
            .lineLimit(1...4)
            .focused($focusedField, equals: .title)
            .onSubmit {
                flushTitle(for: editingTaskId, restoreIfBlank: true)
                focusedField = nil
            }
            .accessibilityLabel("Task title")

            TextField(
                "Task notes",
                text: $draftDetails,
                prompt: Text("Add notes…").foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.85)),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(TaskifyTheme.Typography.body)
            .foregroundStyle(TaskifyTheme.Colors.textSecondary)
            .lineSpacing(3)
            .lineLimit(3...12)
            .focused($focusedField, equals: .details)
            .accessibilityLabel("Task notes")
        }
    }

    // MARK: - Properties

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            inspectorLabel("Status")

            HStack(spacing: 6) {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    TaskifyChip(
                        title: status.displayTitle,
                        isSelected: task.status == status,
                        tone: .forStatus(status),
                        leading: {
                            TaskStatusIcon(status: status, size: 11)
                        }
                    ) {
                        withAnimation(TaskifyTheme.Animation.quick) {
                            onSetStatus(status, task.id)
                        }
                    }
                }
            }
        }
    }

    private var prioritySection: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            inspectorLabel("Priority")

            HStack(spacing: 6) {
                ForEach(TaskPriority.allCases, id: \.self) { priority in
                    TaskifyChip(
                        title: priority.displayTitle,
                        isSelected: task.priority == priority,
                        tone: .forPriority(priority),
                        leading: {
                            if priority != .none {
                                TaskPriorityIndicator(priority: priority)
                            }
                        }
                    ) {
                        withAnimation(TaskifyTheme.Animation.quick) {
                            onSetPriority(priority, task.id)
                        }
                    }
                }
            }
        }
    }

    private var deadlineSection: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            inspectorLabel("Deadline")

            HStack(spacing: 6) {
                ForEach(TaskDuePreset.allCases) { preset in
                    TaskifyChip(
                        title: preset.title,
                        isSelected: matchedDuePreset == preset,
                        tone: preset == .none ? .neutral : .accent
                    ) {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            isShowingCustomDatePicker = false
                            onApplyDuePreset(preset, task.id)
                        }
                    }
                }
            }

            if task.dueAt != nil || isShowingCustomDatePicker {
                HStack(spacing: TaskifyTheme.Spacing.xs) {
                    DatePicker(
                        "Due date",
                        selection: dueDateBinding,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()

                    if let dueAt = task.dueAt {
                        DueDatePill(
                            date: dueAt,
                            isCompleted: task.status == .done,
                            relativeTo: referenceDate,
                            calendar: calendar,
                            showsIcon: false
                        )
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, 2)
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                TaskifyChip(
                    title: "Pick Date…",
                    isSelected: false,
                    tone: .accent,
                    leading: {
                        Image(systemName: "calendar")
                            .font(.system(size: 10, weight: .medium))
                    }
                ) {
                    customPickerDraftDate = referenceDate
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        isShowingCustomDatePicker = true
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    private var matchedDuePreset: TaskDuePreset? {
        guard let dueAt = task.dueAt else {
            return isShowingCustomDatePicker ? nil : TaskDuePreset.none
        }
        if calendar.isDate(dueAt, inSameDayAs: referenceDate) {
            return .today
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: referenceDate),
           calendar.isDate(dueAt, inSameDayAs: tomorrow) {
            return .tomorrow
        }
        return nil
    }

    private var dueDateBinding: Binding<Date> {
        Binding(
            get: { task.dueAt ?? customPickerDraftDate },
            set: { newDate in
                customPickerDraftDate = newDate
                onUpdateDueDate(newDate, task.id)
            }
        )
    }

    // MARK: - Footer

    private var footerBar: some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Created \(formattedTimestamp(task.createdAt))")
                    .font(TaskifyTheme.Typography.monoMeta)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)

                if let completedAt = task.completedAt {
                    Text("Completed \(formattedTimestamp(completedAt))")
                        .font(TaskifyTheme.Typography.monoMeta)
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                }
            }

            Button(role: .destructive) {
                suppressFlushOnDisappear = true
                cancelPendingSaves()
                onDelete(task.id)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .medium))
                    Text("Delete Task")
                        .font(TaskifyTheme.Typography.caption.weight(.medium))
                }
                .foregroundStyle(isDeleteHovered ? TaskifyTheme.Colors.overdue : TaskifyTheme.Colors.overdue.opacity(0.82))
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDeleteHovered ? TaskifyTheme.Colors.overdueFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isDeleteHovered = hovering
                }
            }
            .offset(x: -9)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func inspectorLabel(_ text: String) -> some View {
        Text(text)
            .font(TaskifyTheme.Typography.caption)
            .foregroundStyle(TaskifyTheme.Colors.textTertiary)
    }

    private func formattedTimestamp(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    // MARK: - Auto-save

    private func scheduleTitleSave() {
        titleSaveTask?.cancel()
        titleSaveTask = nil

        guard editingTaskId == task.id else { return }
        let trimmed = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != lastSyncedTitle else { return }

        let targetId = editingTaskId
        titleSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            lastSyncedTitle = trimmed
            titleSaveTask = nil
            onUpdateTitle(trimmed, targetId)
        }
    }

    private func scheduleDetailsSave() {
        detailsSaveTask?.cancel()
        detailsSaveTask = nil

        guard editingTaskId == task.id else { return }
        let pendingDetails = draftDetails
        guard pendingDetails != lastSyncedDetails else { return }

        let targetId = editingTaskId
        detailsSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            lastSyncedDetails = pendingDetails
            detailsSaveTask = nil
            onUpdateDetails(pendingDetails, targetId)
        }
    }

    private func flushTitle(for id: UUID, restoreIfBlank: Bool) {
        titleSaveTask?.cancel()
        titleSaveTask = nil

        let trimmed = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            if restoreIfBlank {
                draftTitle = lastSyncedTitle
            }
            return
        }

        if trimmed != lastSyncedTitle {
            lastSyncedTitle = trimmed
            if restoreIfBlank {
                draftTitle = trimmed
            }
            onUpdateTitle(trimmed, id)
        }
    }

    private func flushDetails(for id: UUID) {
        detailsSaveTask?.cancel()
        detailsSaveTask = nil

        if draftDetails != lastSyncedDetails {
            lastSyncedDetails = draftDetails
            onUpdateDetails(draftDetails, id)
        }
    }

    private func flushPendingEdits(for id: UUID, restoreBlankTitle: Bool) {
        flushTitle(for: id, restoreIfBlank: restoreBlankTitle)
        flushDetails(for: id)
    }

    private func cancelPendingSaves() {
        titleSaveTask?.cancel()
        titleSaveTask = nil
        detailsSaveTask?.cancel()
        detailsSaveTask = nil
    }
}
