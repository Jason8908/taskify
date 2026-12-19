import Foundation
import GRDB

protocol ReminderStoreProtocol: Sendable {
    @discardableResult func create(_ reminder: Reminder) async throws -> Reminder
    @discardableResult func update(_ reminder: Reminder) async throws -> Reminder
    func delete(id: UUID) async throws
    @discardableResult func markFired(id: UUID, at date: Date) async throws -> Reminder
    @discardableResult func dismiss(id: UUID) async throws -> Reminder
    func fetch(id: UUID) async throws -> Reminder?
    func fetchAll() async throws -> [Reminder]
    func fetchUpcoming(asOf date: Date) async throws -> [Reminder]
    func fetchForDate(date: Date, calendar: Calendar) async throws -> [Reminder]
    func fetchInRange(range: Range<Date>) async throws -> [Reminder]
    func fetchForTask(taskId: UUID) async throws -> [Reminder]
    func observeAll() -> AsyncThrowingStream<[Reminder], Error>
    func observeUpcoming(asOf date: Date) -> AsyncThrowingStream<[Reminder], Error>
    func observeForDate(date: Date, calendar: Calendar) -> AsyncThrowingStream<[Reminder], Error>
    func observeForTask(taskId: UUID) -> AsyncThrowingStream<[Reminder], Error>
    func observeInRange(range: Range<Date>) -> AsyncThrowingStream<[Reminder], Error>
}

extension ReminderStoreProtocol {
    @discardableResult
    func markFired(id: UUID, at date: Date = Date()) async throws -> Reminder {
        try await markFired(id: id, at: date)
    }

    func fetchUpcoming(asOf date: Date = Date()) async throws -> [Reminder] {
        try await fetchUpcoming(asOf: date)
    }

    func fetchForDate(date: Date, calendar: Calendar = .current) async throws -> [Reminder] {
        try await fetchForDate(date: date, calendar: calendar)
    }

    func observeUpcoming(asOf date: Date = Date()) -> AsyncThrowingStream<[Reminder], Error> {
        observeUpcoming(asOf: date)
    }

    func observeForDate(date: Date, calendar: Calendar = .current) -> AsyncThrowingStream<[Reminder], Error> {
        observeForDate(date: date, calendar: calendar)
    }
}

struct SQLiteReminderStore: ReminderStoreProtocol {
    private let dbWriter: any DatabaseWriter

    init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    @discardableResult
    func create(_ reminder: Reminder) async throws -> Reminder {
        try await dbWriter.write { db in
            try reminder.insert(db)
            return reminder
        }
    }

    @discardableResult
    func update(_ reminder: Reminder) async throws -> Reminder {
        try await dbWriter.write { db in
            guard try Reminder.exists(db, key: reminder.id) else {
                throw StoreError.notFound(reminder.id)
            }
            try reminder.update(db)
            return reminder
        }
    }

    func delete(id: UUID) async throws {
        try await dbWriter.write { db in
            _ = try Reminder.deleteOne(db, key: id)
        }
    }

    @discardableResult
    func markFired(id: UUID, at date: Date) async throws -> Reminder {
        try await dbWriter.write { db in
            guard var reminder = try Reminder.fetchOne(db, key: id) else {
                throw StoreError.notFound(id)
            }
            reminder.firedAt = date
            try reminder.update(db)
            return reminder
        }
    }

    @discardableResult
    func dismiss(id: UUID) async throws -> Reminder {
        try await dbWriter.write { db in
            guard var reminder = try Reminder.fetchOne(db, key: id) else {
                throw StoreError.notFound(id)
            }
            reminder.isDismissed = true
            try reminder.update(db)
            return reminder
        }
    }

    func fetch(id: UUID) async throws -> Reminder? {
        try await dbWriter.read { db in
            try Reminder.fetchOne(db, key: id)
        }
    }

    func fetchAll() async throws -> [Reminder] {
        try await dbWriter.read { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func fetchUpcoming(asOf date: Date) async throws -> [Reminder] {
        try await dbWriter.read { db in
            try Self.upcomingRequest(asOf: date).fetchAll(db)
        }
    }

    func fetchForDate(date: Date, calendar: Calendar) async throws -> [Reminder] {
        guard let range = Self.dayRange(for: date, calendar: calendar) else {
            return []
        }
        return try await fetchInRange(range: range)
    }

    func fetchInRange(range: Range<Date>) async throws -> [Reminder] {
        try await dbWriter.read { db in
            try Self.inRangeRequest(range: range).fetchAll(db)
        }
    }

    func fetchForTask(taskId: UUID) async throws -> [Reminder] {
        try await dbWriter.read { db in
            try Self.forTaskRequest(taskId: taskId).fetchAll(db)
        }
    }

    func observeAll() -> AsyncThrowingStream<[Reminder], Error> {
        observeValue(in: dbWriter) { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func observeUpcoming(asOf date: Date) -> AsyncThrowingStream<[Reminder], Error> {
        observeValue(in: dbWriter) { db in
            try Self.upcomingRequest(asOf: date).fetchAll(db)
        }
    }

    func observeForDate(date: Date, calendar: Calendar) -> AsyncThrowingStream<[Reminder], Error> {
        guard let range = Self.dayRange(for: date, calendar: calendar) else {
            return AsyncThrowingStream { $0.finish() }
        }
        return observeInRange(range: range)
    }

    func observeForTask(taskId: UUID) -> AsyncThrowingStream<[Reminder], Error> {
        observeValue(in: dbWriter) { db in
            try Self.forTaskRequest(taskId: taskId).fetchAll(db)
        }
    }

    func observeInRange(range: Range<Date>) -> AsyncThrowingStream<[Reminder], Error> {
        observeValue(in: dbWriter) { db in
            try Self.inRangeRequest(range: range).fetchAll(db)
        }
    }

    private static func allRequest() -> QueryInterfaceRequest<Reminder> {
        Reminder.order(Reminder.Columns.remindAt.asc, Reminder.Columns.createdAt.asc)
    }

    private static func upcomingRequest(asOf date: Date) -> QueryInterfaceRequest<Reminder> {
        Reminder
            .filter(Reminder.Columns.isDismissed == false)
            .filter(Reminder.Columns.firedAt == nil)
            .filter(Reminder.Columns.remindAt >= date)
            .order(Reminder.Columns.remindAt.asc, Reminder.Columns.createdAt.asc)
    }

    private static func inRangeRequest(range: Range<Date>) -> QueryInterfaceRequest<Reminder> {
        Reminder
            .filter(Reminder.Columns.remindAt >= range.lowerBound)
            .filter(Reminder.Columns.remindAt < range.upperBound)
            .order(Reminder.Columns.remindAt.asc, Reminder.Columns.createdAt.asc)
    }

    private static func forTaskRequest(taskId: UUID) -> QueryInterfaceRequest<Reminder> {
        Reminder
            .filter(Reminder.Columns.taskId == taskId)
            .order(Reminder.Columns.remindAt.asc, Reminder.Columns.createdAt.asc)
    }

    private static func dayRange(for date: Date, calendar: Calendar) -> Range<Date>? {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            return nil
        }
        return start..<end
    }
}
