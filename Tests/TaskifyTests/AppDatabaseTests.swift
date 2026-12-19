import Foundation
import Testing
@testable import Taskify

private let databaseEpoch = Date(timeIntervalSince1970: 1_700_000_000)

@Suite("AppDatabase")
struct AppDatabaseTests {
    @Test("in-memory database migrates to empty stores")
    func inMemoryInitializationAndMigration() async throws {
        let database = try AppDatabase.inMemory()

        #expect(try await database.tasks.fetchAll().isEmpty)
        #expect(try await database.notes.fetchAll().isEmpty)
        #expect(try await database.reminders.fetchAll().isEmpty)
    }

    @Test("deleting a task detaches its notes and cascades only its reminders")
    func taskDeleteForeignKeyActions() async throws {
        let database = try AppDatabase.inMemory()
        let task = TaskItem(title: "Linked task", createdAt: databaseEpoch)
        let otherTask = TaskItem(title: "Other task", createdAt: databaseEpoch)
        let linkedNote = Note(
            title: "Keep this note",
            body: "Its content survives deletion.",
            taskId: task.id,
            createdAt: databaseEpoch)
        let linkedReminder = Reminder(
            taskId: task.id,
            title: "Delete this reminder",
            remindAt: databaseEpoch,
            createdAt: databaseEpoch)
        let unlinkedReminder = Reminder(
            title: "Keep this reminder",
            remindAt: databaseEpoch,
            createdAt: databaseEpoch)

        try await database.tasks.create(task)
        try await database.tasks.create(otherTask)
        try await database.notes.create(linkedNote)
        try await database.reminders.create(linkedReminder)
        try await database.reminders.create(unlinkedReminder)

        try await database.tasks.delete(id: task.id)

        let detachedNote = try #require(await database.notes.fetch(id: linkedNote.id))
        #expect(detachedNote.taskId == nil)
        #expect(detachedNote.title == linkedNote.title)
        #expect(detachedNote.body == linkedNote.body)
        #expect(try await database.reminders.fetch(id: linkedReminder.id) == nil)
        #expect(try await database.reminders.fetch(id: unlinkedReminder.id) == unlinkedReminder)
        #expect(try await database.tasks.fetch(id: otherTask.id) == otherTask)
    }

    @Test("foreign keys reject notes and reminders with nonexistent task IDs")
    func foreignKeysRejectMissingTasks() async throws {
        let database = try AppDatabase.inMemory()
        let missingTaskId = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let note = Note(title: "Invalid link", taskId: missingTaskId, createdAt: databaseEpoch)
        let reminder = Reminder(
            taskId: missingTaskId,
            title: "Invalid link",
            remindAt: databaseEpoch,
            createdAt: databaseEpoch)

        do {
            try await database.notes.create(note)
            Issue.record("Creating a note with a nonexistent task ID should fail")
        } catch {
            #expect(try await database.notes.fetch(id: note.id) == nil)
        }

        do {
            try await database.reminders.create(reminder)
            Issue.record("Creating a reminder with a nonexistent task ID should fail")
        } catch {
            #expect(try await database.reminders.fetch(id: reminder.id) == nil)
        }
    }

    @Test("file database creates parent directories and persists records across reopen")
    func persistentDatabaseReopens() async throws {
        let temporaryRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("TaskifyTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: temporaryRoot) }
        let databaseURL = temporaryRoot
            .appendingPathComponent("nested", isDirectory: true)
            .appendingPathComponent("taskify.sqlite", isDirectory: false)
        let task = TaskItem(title: "Persistent task", details: "Saved", createdAt: databaseEpoch)
        let note = Note(title: "Persistent note", body: "Saved too", createdAt: databaseEpoch)

        let firstDatabase = try AppDatabase.open(at: databaseURL)
        try await firstDatabase.tasks.create(task)
        try await firstDatabase.notes.create(note)

        #expect(FileManager.default.fileExists(atPath: databaseURL.path))
        #expect(try await firstDatabase.tasks.fetch(id: task.id) == task)

        let reopenedDatabase = try AppDatabase.open(at: databaseURL)
        #expect(try await reopenedDatabase.tasks.fetch(id: task.id) == task)
        #expect(try await reopenedDatabase.notes.fetch(id: note.id) == note)
        #expect(try await reopenedDatabase.reminders.fetchAll().isEmpty)
    }
}
