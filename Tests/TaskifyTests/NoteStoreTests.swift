import Foundation
import Testing
@testable import Taskify

private func noteTestDate(_ seconds: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(seconds))
}

@Suite("SQLiteNoteStore")
struct NoteStoreTests {
    @Test("create, fetch, update, and delete support linked and unlinked notes")
    func crudAndTaskLinks() async throws {
        let database = try AppDatabase.inMemory()
        let createdAt = noteTestDate(1_700_000_000)
        let updatedAt = noteTestDate(1_700_000_100)
        let task = TaskItem(title: "Linked task", createdAt: createdAt)
        try await database.tasks.create(task)
        let linkedNote = Note(title: "Linked", body: "Before", taskId: task.id, createdAt: createdAt)
        let unlinkedNote = Note(title: "Unlinked", createdAt: createdAt)

        #expect(try await database.notes.create(linkedNote) == linkedNote)
        try await database.notes.create(unlinkedNote)
        #expect(try await database.notes.fetch(id: linkedNote.id) == linkedNote)
        #expect(try await database.notes.fetch(id: UUID()) == nil)
        #expect(try await database.notes.fetchForTask(taskId: task.id) == [linkedNote])
        #expect(try await database.notes.fetchForTask(taskId: UUID()).isEmpty)

        var changed = linkedNote
        changed.title = "Updated"
        changed.body = "After"
        let updated = try await database.notes.update(changed, at: updatedAt)
        #expect(updated.title == "Updated")
        #expect(updated.body == "After")
        #expect(updated.updatedAt == updatedAt)
        #expect(try await database.notes.fetch(id: linkedNote.id) == updated)

        let missingID = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
        var missingNote = linkedNote
        missingNote.id = missingID
        do {
            _ = try await database.notes.update(missingNote, at: updatedAt)
            Issue.record("Updating an unknown note should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error updating an unknown note: \(error)")
        }

        try await database.notes.delete(id: linkedNote.id)
        #expect(try await database.notes.fetch(id: linkedNote.id) == nil)
        #expect(try await database.notes.fetch(id: unlinkedNote.id) == unlinkedNote)
    }

    @Test("notes for a task sort by updatedAt and then createdAt descending")
    func taskNoteOrdering() async throws {
        let database = try AppDatabase.inMemory()
        let created = noteTestDate(1_700_000_000)
        let task = TaskItem(title: "Task", createdAt: created)
        try await database.tasks.create(task)
        let newestUpdate = Note(title: "Newest update", taskId: task.id, createdAt: created, updatedAt: noteTestDate(1_700_000_300))
        let newerCreated = Note(title: "Newer creation", taskId: task.id, createdAt: noteTestDate(1_700_000_200), updatedAt: noteTestDate(1_700_000_100))
        let olderCreated = Note(title: "Older creation", taskId: task.id, createdAt: noteTestDate(1_700_000_100), updatedAt: noteTestDate(1_700_000_100))
        let otherTask = TaskItem(title: "Other task", createdAt: created)
        let otherTaskNote = Note(title: "Other task", taskId: otherTask.id, createdAt: created)

        for note in [newestUpdate, olderCreated, newerCreated] {
            try await database.notes.create(note)
        }
        try await database.tasks.create(otherTask)
        try await database.notes.create(otherTaskNote)

        let notes = try await database.notes.fetchForTask(taskId: task.id)
        #expect(notes.map(\.title) == ["Newest update", "Newer creation", "Older creation"])
    }

    @Test("search matches title and body case-insensitively and treats blank queries as all notes")
    func searchBasics() async throws {
        let database = try AppDatabase.inMemory()
        let created = noteTestDate(1_700_000_000)
        let notes = [
            Note(title: "Needle in the title", body: "Nothing here", createdAt: created),
            Note(title: "A separate title", body: "needle in the body", createdAt: noteTestDate(1_700_000_001)),
            Note(title: "MiXeD case", body: "", createdAt: noteTestDate(1_700_000_002)),
            Note(title: "No match", body: "Ordinary text", createdAt: noteTestDate(1_700_000_003)),
        ]
        for note in notes {
            try await database.notes.create(note)
        }

        #expect(try await database.notes.search(query: "Needle").count == 2)
        #expect(try await database.notes.search(query: "MIXED").map(\.id) == [notes[2].id])
        let all = try await database.notes.fetchAll()
        #expect(try await database.notes.search(query: "").map(\.id) == all.map(\.id))
        #expect(try await database.notes.search(query: " \t\n ").map(\.id) == all.map(\.id))
    }

    @Test("search escapes percent, underscore, and backslash as literal characters")
    func searchEscapesLikeWildcards() async throws {
        let database = try AppDatabase.inMemory()
        let created = noteTestDate(1_700_000_000)
        let notes = [
            Note(title: "Price is 100% guaranteed", createdAt: created),
            Note(title: "Price is 1000 guaranteed", createdAt: created),
            Note(title: "An a_b token", createdAt: created),
            Note(title: "An axb token", createdAt: created),
            Note(title: #"A c\d token"#, createdAt: created),
            Note(title: "A cd token", createdAt: created),
            Note(title: "A cXd token", createdAt: created),
        ]
        for note in notes {
            try await database.notes.create(note)
        }

        #expect(try await database.notes.search(query: "100%").map(\.id) == [notes[0].id])
        #expect(try await database.notes.search(query: "a_b").map(\.id) == [notes[2].id])
        #expect(try await database.notes.search(query: #"c\d"#).map(\.id) == [notes[4].id])
    }

    @Test("all and task-specific observations emit initial and changed snapshots")
    func observations() async throws {
        let database = try AppDatabase.inMemory()
        let task = TaskItem(title: "Observed task", createdAt: noteTestDate(1_700_000_000))
        try await database.tasks.create(task)
        var allIterator = database.notes.observeAll().makeAsyncIterator()
        var taskIterator = database.notes.observeForTask(taskId: task.id).makeAsyncIterator()

        #expect(try #require(try await allIterator.next()).isEmpty)
        #expect(try #require(try await taskIterator.next()).isEmpty)

        let note = Note(title: "Observed note", taskId: task.id, createdAt: noteTestDate(1_700_000_100))
        try await database.notes.create(note)
        #expect(try #require(try await allIterator.next()) == [note])
        #expect(try #require(try await taskIterator.next()) == [note])

        try await database.notes.delete(id: note.id)
        #expect(try #require(try await allIterator.next()).isEmpty)
        #expect(try #require(try await taskIterator.next()).isEmpty)
    }
}
