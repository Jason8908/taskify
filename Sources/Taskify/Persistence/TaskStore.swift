import Foundation
import GRDB

protocol TaskStoreProtocol: Sendable {
    @discardableResult func create(_ task: TaskItem) async throws -> TaskItem
    @discardableResult func update(_ task: TaskItem, at now: Date) async throws -> TaskItem
    func delete(id: UUID) async throws
    @discardableResult func setStatus(_ status: TaskStatus, for id: UUID, at now: Date) async throws -> TaskItem
    func fetch(id: UUID) async throws -> TaskItem?
    func fetchAll() async throws -> [TaskItem]
    func fetchActive() async throws -> [TaskItem]
    func fetchCompleted() async throws -> [TaskItem]
    func fetchOverdue(asOf date: Date) async throws -> [TaskItem]
    func fetchDueOn(date: Date, calendar: Calendar) async throws -> [TaskItem]
    func fetchDueIn(range: Range<Date>) async throws -> [TaskItem]
    func observeAll() -> AsyncThrowingStream<[TaskItem], Error>
    func observeActive() -> AsyncThrowingStream<[TaskItem], Error>
    func observeOverdue(asOf date: Date) -> AsyncThrowingStream<[TaskItem], Error>
    func observeDueOn(date: Date, calendar: Calendar) -> AsyncThrowingStream<[TaskItem], Error>
    func observeDueIn(range: Range<Date>) -> AsyncThrowingStream<[TaskItem], Error>
}

extension TaskStoreProtocol {
    @discardableResult
    func update(_ task: TaskItem, at now: Date = Date()) async throws -> TaskItem {
        try await update(task, at: now)
    }

    @discardableResult
    func setStatus(_ status: TaskStatus, for id: UUID, at now: Date = Date()) async throws -> TaskItem {
        try await setStatus(status, for: id, at: now)
    }

    func fetchOverdue(asOf date: Date = Date()) async throws -> [TaskItem] {
        try await fetchOverdue(asOf: date)
    }

    func fetchDueOn(date: Date, calendar: Calendar = .current) async throws -> [TaskItem] {
        try await fetchDueOn(date: date, calendar: calendar)
    }

    func observeOverdue(asOf date: Date = Date()) -> AsyncThrowingStream<[TaskItem], Error> {
        observeOverdue(asOf: date)
    }

    func observeDueOn(date: Date, calendar: Calendar = .current) -> AsyncThrowingStream<[TaskItem], Error> {
        observeDueOn(date: date, calendar: calendar)
    }
}

struct SQLiteTaskStore: TaskStoreProtocol {
    private let dbWriter: any DatabaseWriter

    init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    @discardableResult
    func create(_ task: TaskItem) async throws -> TaskItem {
        try await dbWriter.write { db in
            try task.insert(db)
            return task
        }
    }

    @discardableResult
    func update(_ task: TaskItem, at now: Date) async throws -> TaskItem {
        var taskToUpdate = task
        taskToUpdate.updatedAt = now
        let updatedTask = taskToUpdate
        return try await dbWriter.write { db in
            guard try TaskItem.exists(db, key: updatedTask.id) else {
                throw StoreError.notFound(updatedTask.id)
            }
            try updatedTask.update(db)
            return updatedTask
        }
    }

    func delete(id: UUID) async throws {
        try await dbWriter.write { db in
            _ = try TaskItem.deleteOne(db, key: id)
        }
    }

    @discardableResult
    func setStatus(_ status: TaskStatus, for id: UUID, at now: Date) async throws -> TaskItem {
        try await dbWriter.write { db in
            guard var task = try TaskItem.fetchOne(db, key: id) else {
                throw StoreError.notFound(id)
            }
            task.status = status
            task.completedAt = status == .done ? (task.completedAt ?? now) : nil
            task.updatedAt = now
            try task.update(db)
            return task
        }
    }

    func fetch(id: UUID) async throws -> TaskItem? {
        try await dbWriter.read { db in
            try TaskItem.fetchOne(db, key: id)
        }
    }

    func fetchAll() async throws -> [TaskItem] {
        try await dbWriter.read { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func fetchActive() async throws -> [TaskItem] {
        try await dbWriter.read { db in
            try Self.activeRequest().fetchAll(db)
        }
    }

    func fetchCompleted() async throws -> [TaskItem] {
        try await dbWriter.read { db in
            try TaskItem
                .filter(TaskItem.Columns.status == TaskStatus.done)
                .order(TaskItem.Columns.completedAt.desc, TaskItem.Columns.updatedAt.desc)
                .fetchAll(db)
        }
    }

    func fetchOverdue(asOf date: Date) async throws -> [TaskItem] {
        try await dbWriter.read { db in
            try Self.overdueRequest(asOf: date).fetchAll(db)
        }
    }

    func fetchDueOn(date: Date, calendar: Calendar) async throws -> [TaskItem] {
        guard let range = Self.dayRange(for: date, calendar: calendar) else {
            return []
        }
        return try await fetchDueIn(range: range)
    }

    func fetchDueIn(range: Range<Date>) async throws -> [TaskItem] {
        try await dbWriter.read { db in
            try Self.dueInRequest(range: range).fetchAll(db)
        }
    }

    func observeAll() -> AsyncThrowingStream<[TaskItem], Error> {
        observeValue(in: dbWriter) { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func observeActive() -> AsyncThrowingStream<[TaskItem], Error> {
        observeValue(in: dbWriter) { db in
            try Self.activeRequest().fetchAll(db)
        }
    }

    func observeOverdue(asOf date: Date) -> AsyncThrowingStream<[TaskItem], Error> {
        observeValue(in: dbWriter) { db in
            try Self.overdueRequest(asOf: date).fetchAll(db)
        }
    }

    func observeDueOn(date: Date, calendar: Calendar) -> AsyncThrowingStream<[TaskItem], Error> {
        guard let range = Self.dayRange(for: date, calendar: calendar) else {
            return AsyncThrowingStream { $0.finish() }
        }
        return observeDueIn(range: range)
    }

    func observeDueIn(range: Range<Date>) -> AsyncThrowingStream<[TaskItem], Error> {
        observeValue(in: dbWriter) { db in
            try Self.dueInRequest(range: range).fetchAll(db)
        }
    }

    private static func allRequest() -> QueryInterfaceRequest<TaskItem> {
        TaskItem.order(
            TaskItem.Columns.sortOrder.asc,
            TaskItem.Columns.dueAt.ascNullsLast,
            TaskItem.Columns.createdAt.asc)
    }

    private static func activeRequest() -> QueryInterfaceRequest<TaskItem> {
        TaskItem
            .filter(TaskItem.Columns.status != TaskStatus.done)
            .order(
                TaskItem.Columns.sortOrder.asc,
                TaskItem.Columns.dueAt.ascNullsLast,
                TaskItem.Columns.createdAt.asc)
    }

    private static func overdueRequest(asOf date: Date) -> QueryInterfaceRequest<TaskItem> {
        TaskItem
            .filter(TaskItem.Columns.status != TaskStatus.done)
            .filter(TaskItem.Columns.dueAt != nil)
            .filter(TaskItem.Columns.dueAt < date)
            .order(
                TaskItem.Columns.dueAt.asc,
                TaskItem.Columns.sortOrder.asc,
                TaskItem.Columns.createdAt.asc)
    }

    private static func dueInRequest(range: Range<Date>) -> QueryInterfaceRequest<TaskItem> {
        TaskItem
            .filter(TaskItem.Columns.dueAt >= range.lowerBound)
            .filter(TaskItem.Columns.dueAt < range.upperBound)
            .order(
                TaskItem.Columns.dueAt.asc,
                TaskItem.Columns.sortOrder.asc,
                TaskItem.Columns.createdAt.asc)
    }

    private static func dayRange(for date: Date, calendar: Calendar) -> Range<Date>? {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            return nil
        }
        return start..<end
    }
}
