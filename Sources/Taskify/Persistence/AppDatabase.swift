import Foundation
import GRDB

enum StoreError: Error, Equatable, Sendable {
    case notFound(UUID)
}

final class AppDatabase: Sendable {
    let dbWriter: any DatabaseWriter
    let tasks: SQLiteTaskStore
    let notes: SQLiteNoteStore
    let reminders: SQLiteReminderStore

    private init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
        self.tasks = SQLiteTaskStore(dbWriter: dbWriter)
        self.notes = SQLiteNoteStore(dbWriter: dbWriter)
        self.reminders = SQLiteReminderStore(dbWriter: dbWriter)
    }

    static func openDefault() throws -> AppDatabase {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("Taskify", isDirectory: true)
            .appendingPathComponent("taskify.sqlite", isDirectory: false)
        return try open(at: url)
    }

    static func open(at url: URL) throws -> AppDatabase {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true)
        let writer = try DatabasePool(
            path: url.path(percentEncoded: false),
            configuration: makeConfiguration())
        try makeMigrator().migrate(writer)
        return AppDatabase(dbWriter: writer)
    }

    static func inMemory() throws -> AppDatabase {
        let writer = try DatabaseQueue(configuration: makeConfiguration())
        try makeMigrator().migrate(writer)
        return AppDatabase(dbWriter: writer)
    }

    private static func makeConfiguration() -> Configuration {
        var configuration = Configuration()
        configuration.foreignKeysEnabled = true
        return configuration
    }

    private static func makeMigrator() -> DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_initial") { db in
            try db.create(table: "tasks") { table in
                table.column("id", .blob).primaryKey()
                table.column("title", .text).notNull()
                table.column("details", .text).notNull().defaults(to: "")
                table.column("status", .text).notNull().defaults(to: "todo")
                table.column("priority", .integer).notNull().defaults(to: 0)
                table.column("dueAt", .datetime)
                table.column("completedAt", .datetime)
                table.column("sortOrder", .integer).notNull().defaults(to: 0)
                table.column("createdAt", .datetime).notNull()
                table.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "notes") { table in
                table.column("id", .blob).primaryKey()
                table.column("title", .text).notNull()
                table.column("body", .text).notNull().defaults(to: "")
                table.column("taskId", .blob).references("tasks", onDelete: .setNull)
                table.column("createdAt", .datetime).notNull()
                table.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "reminders") { table in
                table.column("id", .blob).primaryKey()
                table.column("taskId", .blob).references("tasks", onDelete: .cascade)
                table.column("title", .text).notNull()
                table.column("remindAt", .datetime).notNull()
                table.column("firedAt", .datetime)
                table.column("isDismissed", .boolean).notNull().defaults(to: false)
                table.column("createdAt", .datetime).notNull()
            }

            try db.create(index: "tasks_dueAt", on: "tasks", columns: ["dueAt"])
            try db.create(index: "tasks_status", on: "tasks", columns: ["status"])
            try db.create(index: "notes_taskId", on: "notes", columns: ["taskId"])
            try db.create(index: "reminders_remindAt", on: "reminders", columns: ["remindAt"])
            try db.create(index: "reminders_taskId", on: "reminders", columns: ["taskId"])
        }
        return migrator
    }
}

func observeValue<T: Sendable>(
    in dbWriter: any DatabaseWriter,
    fetch: @Sendable @escaping (Database) throws -> T
) -> AsyncThrowingStream<T, Error> {
    AsyncThrowingStream { continuation in
        let observation = ValueObservation.tracking(fetch).values(in: dbWriter)
        let observationTask = Task {
            do {
                for try await value in observation {
                    if case .terminated = continuation.yield(value) {
                        return
                    }
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { @Sendable _ in
            observationTask.cancel()
        }
    }
}
