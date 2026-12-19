import Foundation
import Observation

struct CalendarDaySummary: Equatable, Sendable {
    let date: Date
    let tasks: [TaskItem]
    let reminders: [Reminder]
    let hasOverdueTasks: Bool

    var unfinishedTaskCount: Int { tasks.count { $0.status != .done } }
    var completedTaskCount: Int { tasks.count { $0.status == .done } }
    var reminderCount: Int { reminders.count }
    var totalItemCount: Int { tasks.count + reminders.count }
    var isEmpty: Bool { totalItemCount == 0 }
}

@Observable @MainActor
final class CalendarViewModel {
    private(set) var allTasks: [TaskItem] = []
    private(set) var allReminders: [Reminder] = []
    private(set) var displayedMonth: Date
    private(set) var selectedDate: Date
    var selectedTaskId: UUID?
    var quickAddTitle = ""
    private(set) var errorMessage: String?

    private var tasksByDay: [Date: [TaskItem]] = [:]
    private var remindersByDay: [Date: [Reminder]] = [:]

    @ObservationIgnored private let taskStore: any TaskStoreProtocol
    @ObservationIgnored private let reminderStore: any ReminderStoreProtocol
    @ObservationIgnored private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var taskObservation: Task<Void, Never>?
    @ObservationIgnored private var reminderObservation: Task<Void, Never>?

    init(
        taskStore: any TaskStoreProtocol,
        reminderStore: any ReminderStoreProtocol,
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        let now = nowProvider()
        self.taskStore = taskStore
        self.reminderStore = reminderStore
        self.nowProvider = nowProvider
        self.calendar = calendar
        self.displayedMonth = CalendarMonthGrid.monthStart(for: now, calendar: calendar)
        self.selectedDate = calendar.startOfDay(for: now)
    }

    // MARK: Observation

    func startObserving() {
        stopObserving()

        let taskStream = taskStore.observeAll()
        taskObservation = Task { [weak self] in
            do {
                for try await tasks in taskStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.replaceTasks(with: tasks)
                    self.reconcileSelection()
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }

        let reminderStream = reminderStore.observeAll()
        reminderObservation = Task { [weak self] in
            do {
                for try await reminders in reminderStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.replaceReminders(with: reminders)
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }
    }

    func stopObserving() {
        taskObservation?.cancel()
        reminderObservation?.cancel()
        taskObservation = nil
        reminderObservation = nil
    }

    func refresh() async {
        do {
            async let tasks = taskStore.fetchAll()
            async let reminders = reminderStore.fetchAll()
            let (fetchedTasks, fetchedReminders) = try await (tasks, reminders)
            replaceTasks(with: fetchedTasks)
            replaceReminders(with: fetchedReminders)
            reconcileSelection()
            errorMessage = nil
        } catch {
            errorMessage = "Could not load calendar items. Please try again."
        }
    }

    // MARK: Grid and day queries

    func monthGrid(locale: Locale? = nil) -> CalendarMonthGrid {
        CalendarMonthGrid.generate(
            for: displayedMonth,
            referenceDate: nowProvider(),
            calendar: calendar,
            locale: locale)
    }

    var monthGrid: CalendarMonthGrid { monthGrid() }

    func daySummary(for date: Date) -> CalendarDaySummary {
        let day = calendar.startOfDay(for: date)
        let tasks = tasksByDay[day] ?? []
        let reminders = remindersByDay[day] ?? []
        let startOfToday = calendar.startOfDay(for: nowProvider())
        return CalendarDaySummary(
            date: day,
            tasks: tasks,
            reminders: reminders,
            hasOverdueTasks: day < startOfToday && tasks.contains { $0.status != .done })
    }

    var selectedDaySummary: CalendarDaySummary { daySummary(for: selectedDate) }
    var selectedDayTasks: [TaskItem] { selectedDaySummary.tasks }
    var selectedDayReminders: [Reminder] { selectedDaySummary.reminders }
    var selectedTask: TaskItem? { allTasks.first { $0.id == selectedTaskId } }

    var displayedMonthTaskCount: Int {
        allTasks.count { task in task.dueAt.map { isDate($0, inMonth: displayedMonth) } == true }
    }

    var displayedMonthUnfinishedTaskCount: Int {
        allTasks.count { task in
            task.status != .done && task.dueAt.map { isDate($0, inMonth: displayedMonth) } == true
        }
    }

    var displayedMonthReminderCount: Int {
        allReminders.count { !$0.isDismissed && isDate($0.remindAt, inMonth: displayedMonth) }
    }

    var isViewingCurrentMonth: Bool {
        CalendarMonthGrid.monthStart(for: displayedMonth, calendar: calendar) ==
            CalendarMonthGrid.monthStart(for: nowProvider(), calendar: calendar)
    }

    var isTodaySelected: Bool {
        calendar.isDate(selectedDate, inSameDayAs: nowProvider())
    }

    func linkedTaskTitle(for reminder: Reminder) -> String? {
        guard let taskId = reminder.taskId else { return nil }
        return allTasks.first { $0.id == taskId }?.title
    }

    // MARK: Formatting

    func formattedMonthTitle(locale: Locale = .autoupdatingCurrent) -> String {
        let formatter = dateFormatter(locale: locale)
        formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return formatter.string(from: displayedMonth)
    }

    func formattedMonthSummary() -> String {
        let taskCount = displayedMonthTaskCount
        let reminderCount = displayedMonthReminderCount
        guard taskCount > 0 || reminderCount > 0 else { return "No deadlines" }
        let taskText = taskCount == 1 ? "1 task" : "\(taskCount) tasks"
        let reminderText = reminderCount == 1 ? "1 reminder" : "\(reminderCount) reminders"
        if taskCount == 0 { return reminderText }
        if reminderCount == 0 { return taskText }
        return "\(taskText) · \(reminderText)"
    }

    func formattedSelectedDayHeading(locale: Locale = .autoupdatingCurrent) -> String {
        let formatter = dateFormatter(locale: locale)
        let selectedYear = calendar.component(.year, from: selectedDate)
        let currentYear = calendar.component(.year, from: nowProvider())
        formatter.setLocalizedDateFormatFromTemplate(selectedYear == currentYear ? "EEE, MMMd" : "EEE, MMMdy")
        let heading = formatter.string(from: selectedDate)
        return isTodaySelected ? "Today · \(heading)" : heading
    }

    func formattedSelectedDayShort(locale: Locale = .autoupdatingCurrent) -> String {
        let formatter = dateFormatter(locale: locale)
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter.string(from: selectedDate)
    }

    // MARK: Navigation and selection

    func previousMonth() {
        displayedMonth = CalendarMonthGrid.steppingMonth(by: -1, from: displayedMonth, calendar: calendar)
    }

    func nextMonth() {
        displayedMonth = CalendarMonthGrid.steppingMonth(by: 1, from: displayedMonth, calendar: calendar)
    }

    func jumpToToday() {
        let today = calendar.startOfDay(for: nowProvider())
        displayedMonth = CalendarMonthGrid.monthStart(for: today, calendar: calendar)
        if selectedDate != today {
            selectedDate = today
            selectedTaskId = nil
        }
    }

    func selectDate(_ date: Date) {
        let normalized = calendar.startOfDay(for: date)
        if !isDate(normalized, inMonth: displayedMonth) {
            displayedMonth = CalendarMonthGrid.monthStart(for: normalized, calendar: calendar)
        }
        if normalized != selectedDate {
            selectedDate = normalized
            selectedTaskId = nil
        }
    }

    func selectTask(_ id: UUID?) {
        selectedTaskId = id
    }

    func clearSelection() {
        selectedTaskId = nil
    }

    // MARK: Creation and status

    @discardableResult
    func submitQuickAdd(_ title: String? = nil) async -> TaskItem? {
        let trimmedTitle = (title ?? quickAddTitle).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return nil }

        let now = nowProvider()
        let task = TaskItem(
            title: trimmedTitle,
            status: .todo,
            dueAt: DueDateFormatter.endOfDay(for: selectedDate, calendar: calendar),
            createdAt: now,
            updatedAt: now)
        do {
            let created = try await taskStore.create(task)
            replaceTask(created)
            if title == nil { quickAddTitle = "" }
            errorMessage = nil
            return created
        } catch {
            errorMessage = "Could not save task. Please try again."
            return nil
        }
    }

    @discardableResult
    func toggleCompletion(for task: TaskItem) async -> TaskItem? {
        let status: TaskStatus = task.status == .done ? .todo : .done
        return await setStatus(status, for: task.id)
    }

    @discardableResult
    func setStatus(_ status: TaskStatus, for id: UUID) async -> TaskItem? {
        do {
            let updated = try await taskStore.setStatus(status, for: id, at: nowProvider())
            replaceTask(updated)
            errorMessage = nil
            return updated
        } catch {
            errorMessage = "Could not update task status. Please try again."
            return nil
        }
    }

    // MARK: Editing

    @discardableResult
    func updateTask(_ task: TaskItem) async -> TaskItem? {
        var updated = task
        updated.title = updated.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !updated.title.isEmpty else { return nil }

        let now = nowProvider()
        if updated.status == .done {
            updated.completedAt = updated.completedAt ?? now
        } else {
            updated.completedAt = nil
        }

        do {
            let saved = try await taskStore.update(updated, at: now)
            replaceTask(saved)
            errorMessage = nil
            return saved
        } catch {
            errorMessage = "Could not save task. Please try again."
            return nil
        }
    }

    @discardableResult
    func updateTitle(_ title: String, for id: UUID) async -> TaskItem? {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return nil }
        guard var task = await taskForEditing(id: id) else { return nil }
        guard task.title != trimmedTitle else {
            errorMessage = nil
            return task
        }
        task.title = trimmedTitle
        return await updateTask(task)
    }

    @discardableResult
    func updateDetails(_ details: String, for id: UUID) async -> TaskItem? {
        guard var task = await taskForEditing(id: id) else { return nil }
        guard task.details != details else {
            errorMessage = nil
            return task
        }
        task.details = details
        return await updateTask(task)
    }

    @discardableResult
    func updatePriority(_ priority: TaskPriority, for id: UUID) async -> TaskItem? {
        guard var task = await taskForEditing(id: id) else { return nil }
        guard task.priority != priority else {
            errorMessage = nil
            return task
        }
        task.priority = priority
        return await updateTask(task)
    }

    @discardableResult
    func updateDueDate(_ date: Date?, for id: UUID) async -> TaskItem? {
        guard var task = await taskForEditing(id: id) else { return nil }
        let dueAt = date.map { DueDateFormatter.endOfDay(for: $0, calendar: calendar) }
        guard task.dueAt != dueAt else {
            errorMessage = nil
            return task
        }
        task.dueAt = dueAt
        return await updateTask(task)
    }

    @discardableResult
    func applyDuePreset(_ preset: TaskDuePreset, for id: UUID) async -> TaskItem? {
        let date: Date?
        switch preset {
        case .none:
            date = nil
        case .today:
            date = DueDateFormatter.endOfDay(for: nowProvider(), calendar: calendar)
        case .tomorrow:
            let now = nowProvider()
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            date = DueDateFormatter.endOfDay(for: tomorrow, calendar: calendar)
        }
        return await updateDueDate(date, for: id)
    }

    // MARK: Deletion and reminders

    func deleteTask(id: UUID) async {
        if selectedTaskId == id { selectedTaskId = nil }
        do {
            try await taskStore.delete(id: id)
            replaceTasks(with: allTasks.filter { $0.id != id })
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete task. Please try again."
        }
    }

    func activeReminders(for taskId: UUID) -> [Reminder] {
        allReminders
            .filter { $0.taskId == taskId && !$0.isDismissed }
            .sorted(by: reminderComesFirst)
    }

    @discardableResult
    func addReminder(for taskId: UUID, title: String? = nil, remindAt: Date) async -> Reminder? {
        let task: TaskItem?
        if let cachedTask = allTasks.first(where: { $0.id == taskId }) {
            task = cachedTask
        } else {
            task = try? await taskStore.fetch(id: taskId)
        }
        guard let task else {
            errorMessage = "Task could not be found."
            return nil
        }
        let requestedTitle = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let reminderTitle = requestedTitle.isEmpty
            ? task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            : requestedTitle
        guard !reminderTitle.isEmpty else { return nil }

        do {
            let reminder = try await reminderStore.create(Reminder(
                taskId: taskId,
                title: reminderTitle,
                remindAt: remindAt,
                createdAt: nowProvider()))
            replaceReminder(reminder)
            errorMessage = nil
            return reminder
        } catch {
            errorMessage = "Could not save reminder. Please try again."
            return nil
        }
    }

    @discardableResult
    func snoozeReminder(id: UUID, preset: ReminderSnoozePreset) async -> Reminder? {
        do {
            guard var reminder = try await reminderStore.fetch(id: id) else {
                errorMessage = "Reminder could not be found."
                return nil
            }
            reminder.remindAt = preset.targetDate(from: nowProvider(), calendar: calendar)
            reminder.firedAt = nil
            reminder.isDismissed = false
            let updated = try await reminderStore.update(reminder)
            replaceReminder(updated)
            errorMessage = nil
            return updated
        } catch {
            errorMessage = "Could not snooze reminder. Please try again."
            return nil
        }
    }

    @discardableResult
    func dismissReminder(id: UUID) async -> Reminder? {
        do {
            let dismissed = try await reminderStore.dismiss(id: id)
            replaceReminder(dismissed)
            errorMessage = nil
            return dismissed
        } catch {
            errorMessage = "Could not dismiss reminder. Please try again."
            return nil
        }
    }

    func deleteReminder(id: UUID) async {
        do {
            try await reminderStore.delete(id: id)
            replaceReminders(with: allReminders.filter { $0.id != id })
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete reminder. Please try again."
        }
    }

    // MARK: Indexing

    private func replaceTasks(with tasks: [TaskItem]) {
        allTasks = tasks
        var buckets: [Date: [TaskItem]] = [:]
        for task in tasks {
            guard let dueAt = task.dueAt else { continue }
            buckets[calendar.startOfDay(for: dueAt), default: []].append(task)
        }
        tasksByDay = buckets.mapValues { dayTasks in
            let unfinished = dayTasks.filter { $0.status != .done }.sorted(by: unfinishedTaskComesFirst)
            let completed = dayTasks.filter { $0.status == .done }.sorted(by: completedTaskComesFirst)
            return unfinished + completed
        }
    }

    private func replaceTask(_ task: TaskItem) {
        var tasks = allTasks.filter { $0.id != task.id }
        tasks.append(task)
        replaceTasks(with: tasks)
    }

    private func replaceReminders(with reminders: [Reminder]) {
        allReminders = reminders
        var buckets: [Date: [Reminder]] = [:]
        for reminder in reminders where !reminder.isDismissed {
            buckets[calendar.startOfDay(for: reminder.remindAt), default: []].append(reminder)
        }
        remindersByDay = buckets.mapValues { $0.sorted(by: reminderComesFirst) }
    }

    private func replaceReminder(_ reminder: Reminder) {
        var reminders = allReminders.filter { $0.id != reminder.id }
        reminders.append(reminder)
        replaceReminders(with: reminders)
    }

    private func unfinishedTaskComesFirst(_ lhs: TaskItem, _ rhs: TaskItem) -> Bool {
        guard let lhsDueAt = lhs.dueAt, let rhsDueAt = rhs.dueAt else { return lhs.dueAt != nil }
        if lhsDueAt != rhsDueAt { return lhsDueAt < rhsDueAt }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func completedTaskComesFirst(_ lhs: TaskItem, _ rhs: TaskItem) -> Bool {
        let lhsCompletion = lhs.completedAt ?? lhs.updatedAt
        let rhsCompletion = rhs.completedAt ?? rhs.updatedAt
        if lhsCompletion != rhsCompletion { return lhsCompletion > rhsCompletion }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func reminderComesFirst(_ lhs: Reminder, _ rhs: Reminder) -> Bool {
        if lhs.remindAt != rhs.remindAt { return lhs.remindAt < rhs.remindAt }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func isDate(_ date: Date, inMonth month: Date) -> Bool {
        let dateComponents = calendar.dateComponents([.year, .month], from: date)
        let monthComponents = calendar.dateComponents([.year, .month], from: month)
        return dateComponents.year == monthComponents.year && dateComponents.month == monthComponents.month
    }

    private func dateFormatter(locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        return formatter
    }

    private func taskForEditing(id: UUID) async -> TaskItem? {
        if let task = allTasks.first(where: { $0.id == id }) { return task }
        do {
            guard let task = try await taskStore.fetch(id: id) else {
                errorMessage = "Task could not be found."
                return nil
            }
            return task
        } catch {
            errorMessage = "Could not load task. Please try again."
            return nil
        }
    }

    private func reconcileSelection() {
        if let selectedTaskId, !allTasks.contains(where: { $0.id == selectedTaskId }) {
            self.selectedTaskId = nil
        }
    }
}
