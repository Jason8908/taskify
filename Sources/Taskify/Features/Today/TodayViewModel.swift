import Foundation
import Observation

struct TodayProgress: Equatable, Hashable, Sendable {
    let completedCount: Int
    let totalCount: Int

    var fraction: Double {
        totalCount > 0 ? min(1, max(0, Double(completedCount) / Double(totalCount))) : 0
    }

    var isVisible: Bool { totalCount > 0 }
    var isComplete: Bool { totalCount > 0 && completedCount >= totalCount }
    var label: String { "\(completedCount) of \(totalCount) done" }
}

@Observable @MainActor
final class TodayViewModel {
    private(set) var allTasks: [TaskItem] = []
    private(set) var allReminders: [Reminder] = []
    var selectedTaskId: UUID?
    var quickAddTitle = ""
    private(set) var errorMessage: String?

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
        self.taskStore = taskStore
        self.reminderStore = reminderStore
        self.nowProvider = nowProvider
        self.calendar = calendar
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
                    self.allTasks = tasks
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
                    self.allReminders = reminders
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
            (allTasks, allReminders) = try await (tasks, reminders)
            reconcileSelection()
            errorMessage = nil
        } catch {
            errorMessage = "Could not load today's items. Please try again."
        }
    }

    // MARK: Derived state

    var overdueTasks: [TaskItem] {
        let startOfToday = calendar.startOfDay(for: nowProvider())
        return allTasks
            .filter { $0.status != .done && $0.dueAt.map { $0 < startOfToday } == true }
            .sorted { lhs, rhs in
                guard let lhsDueAt = lhs.dueAt, let rhsDueAt = rhs.dueAt else { return lhs.dueAt != nil }
                if lhsDueAt != rhsDueAt { return lhsDueAt < rhsDueAt }
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
    }

    var dueTodayTasks: [TaskItem] {
        let (startOfToday, startOfTomorrow) = todayBounds
        return allTasks.filter { task in
            guard task.status != .done, let dueAt = task.dueAt else { return false }
            return dueAt >= startOfToday && dueAt < startOfTomorrow
        }
    }

    var todayReminders: [Reminder] {
        let (startOfToday, startOfTomorrow) = todayBounds
        return allReminders
            .filter { !$0.isDismissed && $0.remindAt >= startOfToday && $0.remindAt < startOfTomorrow }
            .sorted { lhs, rhs in
                if lhs.remindAt != rhs.remindAt { return lhs.remindAt < rhs.remindAt }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
    }

    var completedTodayTasks: [TaskItem] {
        let (startOfToday, startOfTomorrow) = todayBounds
        return allTasks
            .filter { task in
                guard task.status == .done, let completedAt = task.completedAt else { return false }
                return completedAt >= startOfToday && completedAt < startOfTomorrow
            }
            .sorted { lhs, rhs in
                guard let lhsCompletedAt = lhs.completedAt, let rhsCompletedAt = rhs.completedAt else {
                    return lhs.completedAt != nil
                }
                if lhsCompletedAt != rhsCompletedAt { return lhsCompletedAt > rhsCompletedAt }
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
    }

    var progress: TodayProgress {
        TodayProgress(
            completedCount: completedTodayTasks.count,
            totalCount: overdueTasks.count + dueTodayTasks.count + completedTodayTasks.count)
    }

    var remainingTaskCount: Int { overdueTasks.count + dueTodayTasks.count }
    var remainingItemCount: Int { remainingTaskCount + todayReminders.count }
    var isAgendaClear: Bool { overdueTasks.isEmpty && dueTodayTasks.isEmpty && todayReminders.isEmpty }
    var selectedTask: TaskItem? { allTasks.first { $0.id == selectedTaskId } }

    func linkedTaskTitle(for reminder: Reminder) -> String? {
        guard let taskId = reminder.taskId else { return nil }
        return allTasks.first { $0.id == taskId }?.title
    }

    func formattedDateSubtitle(locale: Locale = .autoupdatingCurrent) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return formatter.string(from: nowProvider())
    }

    // MARK: Selection

    func selectTask(_ id: UUID?) {
        selectedTaskId = id
    }

    func clearSelection() {
        selectedTaskId = nil
    }

    // MARK: Creation and status

    @discardableResult
    func addQuickTask(_ title: String? = nil) async -> TaskItem? {
        let trimmedTitle = (title ?? quickAddTitle).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return nil }

        let now = nowProvider()
        let task = TaskItem(
            title: trimmedTitle,
            status: .todo,
            dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar),
            createdAt: now,
            updatedAt: now)
        do {
            let created = try await taskStore.create(task)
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
            allReminders.removeAll { $0.id == id }
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete reminder. Please try again."
        }
    }

    private func replaceReminder(_ reminder: Reminder) {
        allReminders.removeAll { $0.id == reminder.id }
        allReminders.append(reminder)
    }

    private func reminderComesFirst(_ lhs: Reminder, _ rhs: Reminder) -> Bool {
        if lhs.remindAt != rhs.remindAt { return lhs.remindAt < rhs.remindAt }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private var todayBounds: (Date, Date) {
        let startOfToday = calendar.startOfDay(for: nowProvider())
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? .distantFuture
        return (startOfToday, startOfTomorrow)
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
