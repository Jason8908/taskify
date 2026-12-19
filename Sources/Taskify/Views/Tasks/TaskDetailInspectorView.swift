import SwiftUI

struct TaskDetailInspectorView: View {
    @Environment(\.reminderCoordinator) private var reminderCoordinator
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.taskifyModalPresented) private var isModalPresented

    let task: TaskItem
    var backTitle: String? = nil
    var referenceDate: Date = Date()
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    var reminders: [Reminder] = []
    var allowsEscapeShortcut: Bool = true
    let onUpdateTitle: (String, UUID) -> Void
    let onUpdateDetails: (String, UUID) -> Void
    let onSetStatus: (TaskStatus, UUID) -> Void
    let onSetPriority: (TaskPriority, UUID) -> Void
    let onUpdateDueDate: (Date?, UUID) -> Void
    let onApplyDuePreset: (TaskDuePreset, UUID) -> Void
    let onAddReminder: ((UUID, Date) -> Void)?
    let onSnoozeReminder: ((UUID, ReminderSnoozePreset) -> Void)?
    let onDismissReminder: ((UUID) -> Void)?
    let onDeleteReminder: ((UUID) -> Void)?
    let onDelete: (UUID) -> Void
    let onClose: () -> Void

    @ViewState private var editingTaskId: UUID
    @ViewState private var draftTitle: String
    @ViewState private var draftDetails: String
    @ViewState private var lastSyncedTitle: String
    @ViewState private var lastSyncedDetails: String
    @ViewState private var titleSaveTask: Task<Void, Never>?
    @ViewState private var detailsSaveTask: Task<Void, Never>?
    @ViewState private var isShowingCustomDatePicker: Bool
    @ViewState private var isDeadlinePickerExpanded: Bool
    @ViewState private var customPickerDraftDate: Date
    @ViewState private var isAddingReminder: Bool
    @ViewState private var isShowingCustomReminderPicker: Bool
    @ViewState private var isReminderDateTimePickerExpanded: Bool
    @ViewState private var customReminderDraftDate: Date
    @ViewState private var suppressFlushOnDisappear = false
    @ViewState private var isBackHovered = false
    @ViewState private var isCloseHovered = false
    @ViewState private var isDeleteHovered = false
    @ViewState private var isSaveReminderHovered = false
    @ViewState private var isCancelReminderHovered = false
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
        locale: Locale = .autoupdatingCurrent,
        reminders: [Reminder] = [],
        allowsEscapeShortcut: Bool = true,
        onUpdateTitle: @escaping (String, UUID) -> Void,
        onUpdateDetails: @escaping (String, UUID) -> Void,
        onSetStatus: @escaping (TaskStatus, UUID) -> Void,
        onSetPriority: @escaping (TaskPriority, UUID) -> Void,
        onUpdateDueDate: @escaping (Date?, UUID) -> Void,
        onApplyDuePreset: @escaping (TaskDuePreset, UUID) -> Void,
        onAddReminder: ((UUID, Date) -> Void)? = nil,
        onSnoozeReminder: ((UUID, ReminderSnoozePreset) -> Void)? = nil,
        onDismissReminder: ((UUID) -> Void)? = nil,
        onDeleteReminder: ((UUID) -> Void)? = nil,
        onDelete: @escaping (UUID) -> Void,
        onClose: @escaping () -> Void,
        initiallyExpandedAddReminder: Bool = false,
        initiallyExpandedCustomDeadline: Bool = false,
        initiallyExpandedCustomReminder: Bool = false
    ) {
        self.task = task
        self.backTitle = backTitle
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.reminders = reminders
        self.allowsEscapeShortcut = allowsEscapeShortcut
        self.onUpdateTitle = onUpdateTitle
        self.onUpdateDetails = onUpdateDetails
        self.onSetStatus = onSetStatus
        self.onSetPriority = onSetPriority
        self.onUpdateDueDate = onUpdateDueDate
        self.onApplyDuePreset = onApplyDuePreset
        self.onAddReminder = onAddReminder
        self.onSnoozeReminder = onSnoozeReminder
        self.onDismissReminder = onDismissReminder
        self.onDeleteReminder = onDeleteReminder
        self.onDelete = onDelete
        self.onClose = onClose
        _editingTaskId = ViewState(wrappedValue: task.id)
        _draftTitle = ViewState(wrappedValue: task.title)
        _draftDetails = ViewState(wrappedValue: task.details)
        _lastSyncedTitle = ViewState(wrappedValue: task.title)
        _lastSyncedDetails = ViewState(wrappedValue: task.details)
        _isShowingCustomDatePicker = ViewState(wrappedValue: initiallyExpandedCustomDeadline)
        _isDeadlinePickerExpanded = ViewState(wrappedValue: initiallyExpandedCustomDeadline)
        _customPickerDraftDate = ViewState(wrappedValue: task.dueAt ?? referenceDate)
        _isAddingReminder = ViewState(wrappedValue: initiallyExpandedAddReminder || initiallyExpandedCustomReminder)
        _isShowingCustomReminderPicker = ViewState(wrappedValue: initiallyExpandedCustomReminder)
        _isReminderDateTimePickerExpanded = ViewState(wrappedValue: initiallyExpandedCustomReminder)
        let defaultReminderTime = calendar.date(byAdding: .hour, value: 1, to: referenceDate)
            ?? referenceDate.addingTimeInterval(3600)
        _customReminderDraftDate = ViewState(wrappedValue: defaultReminderTime)
    }

    var body: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.width < 280
            let horizontalPadding: CGFloat = isCompact ? 14 : 20

            VStack(alignment: .leading, spacing: 0) {
                headerBar(horizontalPadding: horizontalPadding)

                TaskifyHairline()

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 15) {
                            editorBlock

                            TaskifyHairline()

                            statusSection(isCompact: isCompact)

                            prioritySection(isCompact: isCompact)

                            deadlineSection(isCompact: isCompact)

                            if onAddReminder != nil || !reminders.isEmpty {
                                remindersSection(isCompact: isCompact)
                                    .id("inspector-reminders-section")
                            }
                        }
                        .padding(.horizontal, horizontalPadding)
                        .padding(.vertical, 14)
                    }
                    .onChange(of: isAddingReminder) { _, expanded in
                        if expanded {
                            withAnimation(TaskifyTheme.Animation.smooth) {
                                scrollProxy.scrollTo("inspector-reminders-section", anchor: .bottom)
                            }
                        }
                    }
                    .onChange(of: isShowingCustomReminderPicker) { _, expanded in
                        if expanded {
                            withAnimation(TaskifyTheme.Animation.smooth) {
                                scrollProxy.scrollTo("inspector-reminders-section", anchor: .bottom)
                            }
                        }
                    }
                    .onChange(of: isReminderDateTimePickerExpanded) { _, expanded in
                        if expanded {
                            withAnimation(TaskifyTheme.Animation.smooth) {
                                scrollProxy.scrollTo("inspector-reminders-section", anchor: .bottom)
                            }
                        }
                    }
                }

                TaskifyHairline()

                footerBar(horizontalPadding: horizontalPadding)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background(TaskifyTheme.Colors.inspector)
        }
        .frame(maxHeight: .infinity)
        .background(TaskifyTheme.Colors.inspector)
        .onExitCommand {
            guard !isModalPresented else { return }
            if focusedField != nil {
                flushPendingEdits(for: editingTaskId, restoreBlankTitle: true)
                focusedField = nil
            }
        }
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
            isDeadlinePickerExpanded = false
            isAddingReminder = false
            isShowingCustomReminderPicker = false
            isReminderDateTimePickerExpanded = false
            customReminderDraftDate = defaultCustomReminderDate()
            suppressFlushOnDisappear = false
            focusedField = nil
        }
        .onChange(of: isDeadlinePickerExpanded) { _, expanded in
            if !expanded, task.dueAt == nil {
                isShowingCustomDatePicker = false
            }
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

    private var closeEscapeShortcut: KeyboardShortcut? {
        (!isModalPresented && allowsEscapeShortcut && focusedField == nil)
            ? KeyboardShortcut(.escape, modifiers: [])
            : nil
    }

    private func headerBar(horizontalPadding: CGFloat) -> some View {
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
            .keyboardShortcut(closeEscapeShortcut)
            .onHover { hovering in
                withAnimation(TaskifyTheme.Animation.quick) {
                    isCloseHovered = hovering
                }
            }
            .help("Close Inspector (Esc)")
            .accessibilityLabel("Close Inspector")
        }
        .frame(height: 32)
        .padding(.horizontal, horizontalPadding)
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

    private func statusSection(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            inspectorLabel("Status")

            HStack(spacing: isCompact ? 4 : 6) {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    TaskifyChip(
                        title: status.displayTitle,
                        isSelected: task.status == status,
                        tone: .forStatus(status),
                        isCompact: isCompact,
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

    private func prioritySection(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            inspectorLabel("Priority")

            HStack(spacing: isCompact ? 4 : 6) {
                ForEach(TaskPriority.allCases, id: \.self) { priority in
                    TaskifyChip(
                        title: priority.displayTitle,
                        isSelected: task.priority == priority,
                        tone: .forPriority(priority),
                        isCompact: isCompact,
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

    private func deadlineSection(isCompact: Bool) -> some View {
        let formattedUrgencyDue: FormattedDueDate? = task.dueAt.flatMap { dueAt in
            let formatted = DueDateFormatter.format(
                dueAt,
                isCompleted: task.status == .done,
                relativeTo: referenceDate,
                calendar: calendar,
                locale: locale
            )
            return formatted.displayStyle != .inlinePlain ? formatted : nil
        }

        return VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            HStack(alignment: .center, spacing: 6) {
                inspectorLabel("Deadline")

                Spacer(minLength: 0)

                if let formattedUrgencyDue {
                    DueDatePill(formatted: formattedUrgencyDue, showsIcon: false)
                }
            }

            HStack(spacing: isCompact ? 4 : 6) {
                ForEach(TaskDuePreset.allCases) { preset in
                    TaskifyChip(
                        title: preset.title,
                        isSelected: matchedDuePreset == preset,
                        tone: preset == .none ? .neutral : .accent,
                        isCompact: isCompact
                    ) {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            isShowingCustomDatePicker = false
                            isDeadlinePickerExpanded = false
                            onApplyDuePreset(preset, task.id)
                        }
                    }
                }
            }

            if task.dueAt != nil || isShowingCustomDatePicker {
                TaskifyDatePicker(
                    selection: dueDateBinding,
                    isExpanded: $isDeadlinePickerExpanded,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale,
                    style: .card,
                    expandsTriggerToFullWidth: true,
                    accessibilityLabel: "Due date"
                )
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
                        isDeadlinePickerExpanded = true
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

    // MARK: - Reminders

    private func remindersSection(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                inspectorLabel("Reminders")

                if !reminders.isEmpty {
                    Text("\(reminders.count)")
                        .font(TaskifyTheme.Typography.monoMeta)
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary.opacity(0.85))
                }

                Spacer(minLength: 0)

                if isAddingReminder {
                    Button("Cancel") {
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            isAddingReminder = false
                            isShowingCustomReminderPicker = false
                            isReminderDateTimePickerExpanded = false
                        }
                    }
                    .buttonStyle(.plain)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(
                        isCancelReminderHovered
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textTertiary
                    )
                    .onHover { hovering in
                        withAnimation(TaskifyTheme.Animation.quick) {
                            isCancelReminderHovered = hovering
                        }
                    }
                    .accessibilityLabel("Cancel adding reminder")
                }
            }

            if !reminders.isEmpty {
                VStack(spacing: 6) {
                    ForEach(reminders) { reminder in
                        InspectorReminderRow(
                            reminder: reminder,
                            taskTitle: task.title,
                            referenceDate: referenceDate,
                            calendar: calendar,
                            locale: locale,
                            onSnooze: onSnoozeReminder.map { handler in
                                { preset in handler(reminder.id, preset) }
                            },
                            onDismiss: onDismissReminder.map { handler in
                                { handler(reminder.id) }
                            },
                            onDelete: onDeleteReminder.map { handler in
                                { handler(reminder.id) }
                            }
                        )
                    }
                }
            }

            if onAddReminder != nil {
                if isAddingReminder {
                    inlineAddReminderPanel(isCompact: isCompact)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    TaskifyChip(
                        title: "Add Reminder",
                        isSelected: false,
                        tone: .accent,
                        leading: {
                            Image(systemName: "plus")
                                .font(.system(size: 10, weight: .semibold))
                        }
                    ) {
                        customReminderDraftDate = defaultCustomReminderDate()
                        withAnimation(TaskifyTheme.Animation.smooth) {
                            isAddingReminder = true
                            isShowingCustomReminderPicker = false
                            isReminderDateTimePickerExpanded = false
                        }
                    }
                    .padding(.top, reminders.isEmpty ? 2 : 4)
                }
            }
        }
    }

    private func inlineAddReminderPanel(isCompact: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)

        return VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
            HStack(spacing: isCompact ? 3.5 : 5) {
                TaskifyChip(
                    title: "In 1h",
                    isSelected: false,
                    tone: .accent,
                    isCompact: isCompact
                ) {
                    let target = QuickAddReminderDraft(preset: .in1Hour)
                        .resolvedRemindAt(relativeTo: referenceDate, calendar: calendar)
                    submitNewReminder(at: target)
                }
                .fixedSize(horizontal: true, vertical: false)

                TaskifyChip(
                    title: "Tomorrow 9 AM",
                    isSelected: false,
                    tone: .accent,
                    isCompact: isCompact
                ) {
                    let target = QuickAddReminderDraft(preset: .tomorrowMorning)
                        .resolvedRemindAt(relativeTo: referenceDate, calendar: calendar)
                    submitNewReminder(at: target)
                }
                .fixedSize(horizontal: true, vertical: false)

                TaskifyChip(
                    title: "Custom…",
                    isSelected: isShowingCustomReminderPicker,
                    tone: .accent,
                    isCompact: isCompact
                ) {
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        isShowingCustomReminderPicker.toggle()
                        isReminderDateTimePickerExpanded = isShowingCustomReminderPicker
                        if isShowingCustomReminderPicker {
                            customReminderDraftDate = defaultCustomReminderDate()
                        }
                    }
                }
                .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 0)
            }

            if isShowingCustomReminderPicker {
                VStack(alignment: .leading, spacing: TaskifyTheme.Spacing.xs) {
                    TaskifyDateTimePicker(
                        selection: $customReminderDraftDate,
                        isExpanded: $isReminderDateTimePickerExpanded,
                        referenceDate: referenceDate,
                        calendar: calendar,
                        locale: locale,
                        style: .embedded,
                        expandsTriggerToFullWidth: true,
                        accessibilityLabel: "Remind at"
                    )

                    TaskifyHairline()

                    HStack(spacing: TaskifyTheme.Spacing.xs) {
                        Spacer(minLength: 0)

                        Button("Cancel") {
                            withAnimation(TaskifyTheme.Animation.smooth) {
                                isShowingCustomReminderPicker = false
                                isReminderDateTimePickerExpanded = false
                                isAddingReminder = false
                            }
                        }
                        .buttonStyle(.plain)
                        .font(TaskifyTheme.Typography.caption.weight(.medium))
                        .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                .fill(TaskifyTheme.Colors.subtleFill)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))

                        Button("Save") {
                            submitNewReminder(at: customReminderDraftDate)
                        }
                        .buttonStyle(.plain)
                        .font(TaskifyTheme.Typography.caption.weight(.semibold))
                        .foregroundStyle(TaskifyTheme.Colors.accentButtonText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                                .fill(isSaveReminderHovered ? TaskifyTheme.Colors.accentHover : TaskifyTheme.Colors.accent)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
                        .onHover { hovering in
                            withAnimation(TaskifyTheme.Animation.quick) {
                                isSaveReminderHovered = hovering
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(.top, 2)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            shape.fill(
                colorScheme == .dark
                    ? TaskifyTheme.Colors.canvas
                    : TaskifyTheme.Colors.elevatedSurface
            )
        )
        .overlay(
            shape.strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 1)
        )
        .padding(.top, 2)
    }

    private func defaultCustomReminderDate() -> Date {
        calendar.date(byAdding: .hour, value: 1, to: referenceDate)
            ?? referenceDate.addingTimeInterval(3600)
    }

    private func submitNewReminder(at date: Date) {
        onAddReminder?(task.id, date)
        withAnimation(TaskifyTheme.Animation.smooth) {
            isAddingReminder = false
            isShowingCustomReminderPicker = false
            isReminderDateTimePickerExpanded = false
        }
        if let reminderCoordinator {
            Task {
                await reminderCoordinator.requestAuthorizationIfNeeded()
            }
        }
    }

    // MARK: - Footer

    private func footerBar(horizontalPadding: CGFloat) -> some View {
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
        .padding(.horizontal, horizontalPadding)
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

// MARK: - Inspector Reminder Row

private struct InspectorReminderRow: View {
    @Environment(\.colorScheme) private var colorScheme

    let reminder: Reminder
    let taskTitle: String
    let referenceDate: Date
    let calendar: Calendar
    let locale: Locale
    let onSnooze: ((ReminderSnoozePreset) -> Void)?
    let onDismiss: (() -> Void)?
    let onDelete: (() -> Void)?

    @ViewState private var isSnoozeHovered = false
    @ViewState private var isDismissHovered = false
    @ViewState private var isDeleteHovered = false

    private var distinctTitle: String? {
        let trimmedReminder = reminder.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTask = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedReminder.isEmpty else { return nil }
        return trimmedReminder.caseInsensitiveCompare(trimmedTask) == .orderedSame
            ? nil
            : trimmedReminder
    }

    private var formattedDateTime: String {
        let dayText = DueDateFormatter.format(
            reminder.remindAt,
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
        return "\(dayText) · \(timeFormatter.string(from: reminder.remindAt))"
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)

        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .center, spacing: 6) {
                Image(systemName: "bell")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(TaskifyTheme.Colors.todayText)
                    .frame(width: 14, height: 14)
                    .accessibilityHidden(true)

                Text(formattedDateTime)
                    .font(TaskifyTheme.Typography.monoMeta)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                HStack(spacing: 1) {
                    if let onSnooze {
                        snoozeMenu(onSnooze: onSnooze)
                    }

                    if let onDismiss {
                        dismissButton(action: onDismiss)
                    }

                    if let onDelete {
                        deleteButton(action: onDelete)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }

            if let distinctTitle {
                Text(distinctTitle)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .padding(.leading, 20)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            shape.fill(
                colorScheme == .dark
                    ? TaskifyTheme.Colors.canvas
                    : TaskifyTheme.Colors.elevatedSurface
            )
        )
        .overlay(
            shape.strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 1)
        )
        .contextMenu {
            if let onSnooze {
                Menu("Snooze") {
                    ForEach(ReminderSnoozePreset.allCases) { preset in
                        Button(preset.title) {
                            onSnooze(preset)
                        }
                    }
                }
            }

            if let onDismiss {
                Button("Dismiss", action: onDismiss)
            }

            if let onDelete {
                Button("Delete", role: .destructive, action: onDelete)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func snoozeMenu(onSnooze: @escaping (ReminderSnoozePreset) -> Void) -> some View {
        Menu {
            ForEach(ReminderSnoozePreset.allCases) { preset in
                Button(preset.title) {
                    onSnooze(preset)
                }
            }
        } label: {
            Image(systemName: "zzz")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(
                    isSnoozeHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isSnoozeHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isSnoozeHovered = hovering
            }
        }
        .help("Snooze reminder")
        .accessibilityLabel("Snooze reminder")
    }

    private func dismissButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "bell.slash")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(
                    isDismissHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDismissHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isDismissHovered = hovering
            }
        }
        .help("Dismiss reminder")
        .accessibilityLabel("Dismiss reminder")
    }

    private func deleteButton(action: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: action) {
            Image(systemName: "trash")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(
                    isDeleteHovered
                        ? TaskifyTheme.Colors.overdue
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 22, height: 22)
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
        .help("Delete reminder")
        .accessibilityLabel("Delete reminder")
    }
}
