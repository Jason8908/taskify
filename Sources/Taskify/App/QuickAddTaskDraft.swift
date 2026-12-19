import Foundation

enum QuickAddDuePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case none
    case today
    case tomorrow
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "None"
        case .today: "Today"
        case .tomorrow: "Tomorrow"
        case .custom: "Pick Date"
        }
    }
}

enum QuickAddError: Error, Equatable, Sendable {
    case emptyTitle
}

struct QuickAddTaskDraft: Equatable, Sendable {
    var title: String = ""
    var details: String = ""
    var duePreset: QuickAddDuePreset = .none
    var customDueDate: Date = Date()
    var priority: TaskPriority = .none

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedDetails: String { details.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSubmit: Bool { !trimmedTitle.isEmpty }

    func resolvedDueDate(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Date? {
        switch duePreset {
        case .none:
            nil
        case .today:
            DueDateFormatter.endOfDay(for: now, calendar: calendar)
        case .tomorrow:
            DueDateFormatter.endOfDay(
                for: calendar.date(byAdding: .day, value: 1, to: now) ?? now,
                calendar: calendar)
        case .custom:
            DueDateFormatter.endOfDay(for: customDueDate, calendar: calendar)
        }
    }

    func makeTaskItem(now: Date = Date(), calendar: Calendar = .current) throws(QuickAddError) -> TaskItem {
        guard canSubmit else {
            throw .emptyTitle
        }
        return TaskItem(
            title: trimmedTitle,
            details: trimmedDetails,
            status: .todo,
            priority: priority,
            dueAt: resolvedDueDate(relativeTo: now, calendar: calendar),
            createdAt: now,
            updatedAt: now)
    }

    @discardableResult
    func submit(
        to store: any TaskStoreProtocol,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async throws -> TaskItem {
        let task = try makeTaskItem(now: now, calendar: calendar)
        return try await store.create(task)
    }
}
