import Foundation
import Observation

// MARK: - Filtering

enum TaskFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
    case active
    case completed
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: "Active"
        case .completed: "Completed"
        case .all: "All"
        }
    }
}

enum TaskDuePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case none
    case today
    case tomorrow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "None"
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        }
    }
}

@Observable @MainActor
final class TasksViewModel {
    private(set) var allTasks: [TaskItem] = []
    private(set) var allReminders: [Reminder] = []
    var filter: TaskFilter = .active
    var selectedTaskId: UUID?
    var quickAddTitle = ""
    private(set) var errorMessage: String?

    @ObservationIgnored private let store: any TaskStoreProtocol
    @ObservationIgnored private let reminderStore: (any ReminderStoreProtocol)?
    @ObservationIgnored private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var observationTask: Task<Void, Never>?
    @ObservationIgnored private var reminderObservationTask: Task<Void, Never>?

    init(
        store: any TaskStoreProtocol,
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        calendar: Calendar = .current,
        reminderStore: (any ReminderStoreProtocol)? = nil
    ) {
        self.store = store
        self.reminderStore = reminderStore
        self.nowProvider = nowProvider
        self.calendar = calendar
    }

    // MARK: Observation

    func startObserving() {
        stopObserving()
        let taskStream = store.observeAll()
        observationTask = Task { [weak self] in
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

        if let reminderStore {
            let reminderStream = reminderStore.observeAll()
            reminderObservationTask = Task { [weak self] in
                do {
                    for try await reminders in reminderStream {
                        guard !Task.isCancelled, let self else { return }
                        self.allReminders = reminders
                    }
                } catch {
                    // The database observation ends when its stream fails.
                }
            }
        }
    }

    func stopObserving() {
        observationTask?.cancel()
        reminderObservationTask?.cancel()
        observationTask = nil
        reminderObservationTask = nil
    }

    func refresh() async {
        do {
            allTasks = try await store.fetchAll()
            if let reminderStore {
                allReminders = try await reminderStore.fetchAll()
            } else {
                allReminders = []
            }
            reconcileSelection()
            errorMessage = nil
        } catch {
            errorMessage = "Could not load tasks. Please try again."
        }
    }

    // MARK: Derived state

    var filteredTasks: [TaskItem] {
        switch filter {
        case .active:
            allTasks.filter { $0.status != .done }
        case .completed:
            allTasks
                .filter { $0.status == .done }
                .sorted { lhs, rhs in
                    let lhsRecency = lhs.completedAt ?? lhs.updatedAt
                    let rhsRecency = rhs.completedAt ?? rhs.updatedAt
                    if lhsRecency != rhsRecency { return lhsRecency > rhsRecency }
                    if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
                    return lhs.id.uuidString < rhs.id.uuidString
                }
        case .all:
            allTasks
        }
    }

    var activeCount: Int { count(for: .active) }
    var completedCount: Int { count(for: .completed) }
    var totalCount: Int { allTasks.count }
    var currentFilterCount: Int { count(for: filter) }
    var selectedTask: TaskItem? { allTasks.first { $0.id == selectedTaskId } }

    func count(for filter: TaskFilter) -> Int {
        switch filter {
        case .active:
            allTasks.count { $0.status != .done }
        case .completed:
            allTasks.count { $0.status == .done }
        case .all:
            allTasks.count
        }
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
        let task = TaskItem(title: trimmedTitle, status: .todo, createdAt: now, updatedAt: now)
        do {
            let created = try await store.create(task)
            if title == nil { quickAddTitle = "" }
            if filter == .completed { filter = .active }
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
            let updated = try await store.setStatus(status, for: id, at: nowProvider())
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
            let saved = try await store.update(updated, at: now)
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

    // MARK: Deletion

    func deleteTask(id: UUID) async {
        if selectedTaskId == id { selectedTaskId = nil }
        do {
            try await store.delete(id: id)
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete task. Please try again."
        }
    }

    // MARK: Reminders

    func activeReminders(for taskId: UUID) -> [Reminder] {
        allReminders
            .filter { $0.taskId == taskId && !$0.isDismissed }
            .sorted(by: reminderComesFirst)
    }

    @discardableResult
    func addReminder(for taskId: UUID, title: String? = nil, remindAt: Date) async -> Reminder? {
        guard let reminderStore else { return nil }
        let task: TaskItem?
        if let cachedTask = allTasks.first(where: { $0.id == taskId }) {
            task = cachedTask
        } else {
            task = try? await store.fetch(id: taskId)
        }
        guard let task else {
            errorMessage = "Task could not be found."
            return nil
        }
        let reminderTitle = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = reminderTitle.isEmpty
            ? task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            : reminderTitle
        guard !resolvedTitle.isEmpty else { return nil }

        do {
            let reminder = try await reminderStore.create(Reminder(
                taskId: taskId,
                title: resolvedTitle,
                remindAt: remindAt,
                createdAt: nowProvider()))
            replaceReminderInState(reminder)
            errorMessage = nil
            return reminder
        } catch {
            errorMessage = "Could not save reminder. Please try again."
            return nil
        }
    }

    @discardableResult
    func snoozeReminder(id: UUID, preset: ReminderSnoozePreset) async -> Reminder? {
        guard let reminderStore else { return nil }
        do {
            guard var reminder = try await reminderStore.fetch(id: id) else {
                errorMessage = "Reminder could not be found."
                return nil
            }
            reminder.remindAt = preset.targetDate(from: nowProvider(), calendar: calendar)
            reminder.firedAt = nil
            reminder.isDismissed = false
            let updated = try await reminderStore.update(reminder)
            replaceReminderInState(updated)
            errorMessage = nil
            return updated
        } catch {
            errorMessage = "Could not snooze reminder. Please try again."
            return nil
        }
    }

    @discardableResult
    func dismissReminder(id: UUID) async -> Reminder? {
        guard let reminderStore else { return nil }
        do {
            let dismissed = try await reminderStore.dismiss(id: id)
            replaceReminderInState(dismissed)
            errorMessage = nil
            return dismissed
        } catch {
            errorMessage = "Could not dismiss reminder. Please try again."
            return nil
        }
    }

    func deleteReminder(id: UUID) async {
        guard let reminderStore else { return }
        do {
            try await reminderStore.delete(id: id)
            allReminders.removeAll { $0.id == id }
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete reminder. Please try again."
        }
    }

    private func replaceReminderInState(_ reminder: Reminder) {
        allReminders.removeAll { $0.id == reminder.id }
        allReminders.append(reminder)
    }

    private func reminderComesFirst(_ lhs: Reminder, _ rhs: Reminder) -> Bool {
        if lhs.remindAt != rhs.remindAt { return lhs.remindAt < rhs.remindAt }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private func taskForEditing(id: UUID) async -> TaskItem? {
        if let task = allTasks.first(where: { $0.id == id }) { return task }
        do {
            guard let task = try await store.fetch(id: id) else {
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
