import Foundation
import Testing
@testable import Taskify

private final class MutableNoteTestDate: @unchecked Sendable {
    private let lock = NSLock()
    private var currentDate: Date

    init(_ date: Date) {
        currentDate = date
    }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return currentDate
    }

    func set(_ date: Date) {
        lock.lock()
        defer { lock.unlock() }
        currentDate = date
    }
}

private func noteViewModelTestDate(_ seconds: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(seconds))
}

@Suite("NotesViewModel")
struct NotesViewModelTests {
    @Test("observation publishes initial notes and tasks and reacts to external changes")
    @MainActor
    func reactiveObservation() async throws {
        let database = try AppDatabase.inMemory()
        let initialTime = noteViewModelTestDate(1_700_000_000)
        let initialTask = TaskItem(title: "Initial task", createdAt: initialTime)
        let initialNote = Note(title: "Initial note", createdAt: initialTime)
        try await database.tasks.create(initialTask)
        try await database.notes.create(initialNote)

        let viewModel = NotesViewModel(noteStore: database.notes, taskStore: database.tasks)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForViewModel(viewModel) { $0.allNotes.count == 1 && $0.allTasks.count == 1 }
        #expect(viewModel.allNotes.map(\.id) == [initialNote.id])
        #expect(viewModel.allTasks.map(\.id) == [initialTask.id])

        let addedNote = Note(title: "External note", createdAt: initialTime.addingTimeInterval(1))
        try await database.notes.create(addedNote)
        await waitForViewModel(viewModel) { $0.allNotes.contains(where: { $0.id == addedNote.id }) }

        var changedNote = addedNote
        changedNote.title = "Updated externally"
        let noteUpdateTime = initialTime.addingTimeInterval(2)
        _ = try await database.notes.update(changedNote, at: noteUpdateTime)
        await waitForViewModel(viewModel) {
            $0.allNotes.first(where: { $0.id == addedNote.id })?.title == "Updated externally"
        }

        let addedTask = TaskItem(title: "External task", createdAt: initialTime.addingTimeInterval(3))
        try await database.tasks.create(addedTask)
        await waitForViewModel(viewModel) { $0.allTasks.contains(where: { $0.id == addedTask.id }) }

        var changedTask = addedTask
        changedTask.title = "Updated task externally"
        _ = try await database.tasks.update(changedTask, at: initialTime.addingTimeInterval(4))
        await waitForViewModel(viewModel) {
            $0.allTasks.first(where: { $0.id == addedTask.id })?.title == "Updated task externally"
        }

        try await database.notes.delete(id: addedNote.id)
        try await database.tasks.delete(id: addedTask.id)
        await waitForViewModel(viewModel) {
            !$0.allNotes.contains(where: { $0.id == addedNote.id })
                && !$0.allTasks.contains(where: { $0.id == addedTask.id })
        }
        #expect(viewModel.totalCount == 1)
        #expect(viewModel.allTasks.map(\.id) == [initialTask.id])
    }

    @Test("creation persists normalized and empty titles and immediately selects each note")
    @MainActor
    func createNoteAndSelection() async throws {
        let database = try AppDatabase.inMemory()
        let now = noteViewModelTestDate(1_700_000_100)
        let task = TaskItem(title: "Optional link", createdAt: now)
        try await database.tasks.create(task)
        let viewModel = NotesViewModel(
            noteStore: database.notes,
            taskStore: database.tasks,
            nowProvider: { now })

        let emptyTitle = try #require(await viewModel.createNote(title: " \n ", body: "  body stays  "))
        #expect(emptyTitle.title.isEmpty)
        #expect(emptyTitle.body == "  body stays  ")
        #expect(emptyTitle.taskId == nil)
        #expect(emptyTitle.createdAt == now)
        #expect(emptyTitle.updatedAt == now)
        #expect(viewModel.selectedNoteId == emptyTitle.id)
        #expect(viewModel.selectedNote == emptyTitle)
        #expect(try await database.notes.fetch(id: emptyTitle.id) == emptyTitle)

        let linkedNote = try #require(await viewModel.createNote(title: "  Linked note \n", taskId: task.id))
        #expect(linkedNote.title == "Linked note")
        #expect(linkedNote.taskId == task.id)
        #expect(viewModel.selectedNoteId == linkedNote.id)
        #expect(viewModel.selectedNote == linkedNote)
        #expect(try await database.notes.fetch(id: linkedNote.id) == linkedNote)
        #expect(viewModel.totalCount == 2)
        #expect(viewModel.errorMessage == nil)
    }

    @Test("title and body edits persist, normalize title, preserve body, and skip no-op writes")
    @MainActor
    func updateTitleAndBody() async throws {
        let database = try AppDatabase.inMemory()
        let initialTime = noteViewModelTestDate(1_700_000_200)
        let firstEditTime = initialTime.addingTimeInterval(10)
        let noOpTime = initialTime.addingTimeInterval(20)
        let secondEditTime = initialTime.addingTimeInterval(30)
        let clock = MutableNoteTestDate(firstEditTime)
        let note = Note(title: "Original", body: "Before", createdAt: initialTime)
        try await database.notes.create(note)
        let viewModel = NotesViewModel(
            noteStore: database.notes,
            taskStore: database.tasks,
            nowProvider: { clock.now() })

        let titled = try #require(await viewModel.updateTitle(id: note.id, title: "  Renamed \n"))
        #expect(titled.title == "Renamed")
        #expect(titled.updatedAt == firstEditTime)
        #expect(try await database.notes.fetch(id: note.id) == titled)

        clock.set(noOpTime)
        let unchangedTitle = try #require(await viewModel.updateTitle(id: note.id, title: "Renamed"))
        #expect(unchangedTitle.updatedAt == firstEditTime)
        #expect(try await database.notes.fetch(id: note.id)?.updatedAt == firstEditTime)

        let clearedTitle = try #require(await viewModel.updateTitle(id: note.id, title: " \t\n"))
        #expect(clearedTitle.title.isEmpty)
        #expect(clearedTitle.updatedAt == noOpTime)

        clock.set(secondEditTime)
        let body = "  keep all whitespace \n\t"
        let changedBody = try #require(await viewModel.updateBody(id: note.id, body: body))
        #expect(changedBody.body == body)
        #expect(changedBody.updatedAt == secondEditTime)
        #expect(try await database.notes.fetch(id: note.id) == changedBody)

        clock.set(secondEditTime.addingTimeInterval(10))
        let unchangedBody = try #require(await viewModel.updateBody(id: note.id, body: body))
        #expect(unchangedBody.updatedAt == secondEditTime)
        #expect(try await database.notes.fetch(id: note.id)?.updatedAt == secondEditTime)
        #expect(viewModel.errorMessage == nil)
    }

    @Test("live search matches titles and bodies case-insensitively and preserves deterministic ordering")
    @MainActor
    func liveSearchAndSorting() async throws {
        let database = try AppDatabase.inMemory()
        let oldestID = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
        let tiedLowID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let tiedHighID = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
        let titleMatch = Note(id: tiedHighID, title: "Needle in title", createdAt: noteViewModelTestDate(40), updatedAt: noteViewModelTestDate(40))
        let bodyMatch = Note(title: "Separate title", body: "needle in body", createdAt: noteViewModelTestDate(50), updatedAt: noteViewModelTestDate(50))
        let tiedMatch = Note(id: tiedLowID, title: "MiXeD token", createdAt: noteViewModelTestDate(30), updatedAt: noteViewModelTestDate(30))
        let tiedOther = Note(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!,
            title: "Tie after UUID",
            createdAt: noteViewModelTestDate(30),
            updatedAt: noteViewModelTestDate(30))
        let oldest = Note(id: oldestID, title: "Oldest", createdAt: noteViewModelTestDate(10), updatedAt: noteViewModelTestDate(10))
        // Distinct IDs are used for all records while preserving an explicit UUID tie-break.
        let stableTie = Note(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            title: "Tie before UUID",
            createdAt: noteViewModelTestDate(30),
            updatedAt: noteViewModelTestDate(30))
        let notes = [titleMatch, bodyMatch, tiedMatch, tiedOther, oldest, stableTie]
        for note in notes {
            try await database.notes.create(note)
        }
        let task = TaskItem(title: "Refresh task", createdAt: noteViewModelTestDate(60))
        try await database.tasks.create(task)
        let viewModel = NotesViewModel(noteStore: database.notes, taskStore: database.tasks)
        await viewModel.refresh()

        #expect(viewModel.allTasks == [task])
        #expect(viewModel.totalCount == notes.count)
        #expect(viewModel.filteredNotes.map(\.id) == [
            bodyMatch.id, titleMatch.id, stableTie.id, tiedMatch.id, tiedOther.id, oldest.id,
        ])

        viewModel.searchQuery = "  NEEDLE  "
        #expect(viewModel.isSearching)
        #expect(viewModel.filteredNotes.map(\.id) == [bodyMatch.id, titleMatch.id])
        #expect(viewModel.filteredCount == 2)

        viewModel.searchQuery = "mixed"
        #expect(viewModel.filteredNotes.map(\.id) == [tiedMatch.id])
        viewModel.searchQuery = " \t\n "
        #expect(!viewModel.isSearching)
        #expect(viewModel.filteredNotes.map(\.id) == [
            bodyMatch.id, titleMatch.id, stableTie.id, tiedMatch.id, tiedOther.id, oldest.id,
        ])

        viewModel.searchQuery = "needle"
        viewModel.clearSearch()
        #expect(viewModel.searchQuery.isEmpty)
        #expect(viewModel.filteredNotes.count == notes.count)
    }

    @Test("task links support link, unlink, completed retention, and foreign-key detachment")
    @MainActor
    func taskLinksAndLinkableTasks() async throws {
        let database = try AppDatabase.inMemory()
        let initialTime = noteViewModelTestDate(1_700_000_300)
        let updateTime = initialTime.addingTimeInterval(10)
        let laterTime = initialTime.addingTimeInterval(20)
        let clock = MutableNoteTestDate(updateTime)
        let firstActive = TaskItem(title: "First active", sortOrder: 0, createdAt: initialTime)
        let secondActive = TaskItem(title: "Second active", sortOrder: 1, createdAt: initialTime)
        let completed = TaskItem(title: "Completed", status: .done, sortOrder: 2, createdAt: initialTime)
        let note = Note(title: "Link me", taskId: completed.id, createdAt: initialTime)
        try await database.tasks.create(firstActive)
        try await database.tasks.create(secondActive)
        try await database.tasks.create(completed)
        try await database.notes.create(note)

        let viewModel = NotesViewModel(
            noteStore: database.notes,
            taskStore: database.tasks,
            nowProvider: { clock.now() })
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForViewModel(viewModel) { $0.allNotes.count == 1 && $0.allTasks.count == 3 }
        viewModel.selectNote(note.id)

        #expect(viewModel.linkedTask(for: note) == completed)
        #expect(viewModel.linkableTasks.map(\.id) == [firstActive.id, secondActive.id, completed.id])
        #expect(viewModel.linkableTasks(for: note).map(\.id) == [firstActive.id, secondActive.id, completed.id])

        let linked = try #require(await viewModel.setLinkedTask(id: note.id, taskId: firstActive.id))
        #expect(linked.taskId == firstActive.id)
        #expect(linked.updatedAt == updateTime)
        #expect(viewModel.linkedTask(for: linked) == firstActive)

        clock.set(laterTime)
        let noOpLink = try #require(await viewModel.setLinkedTask(id: note.id, taskId: firstActive.id))
        #expect(noOpLink.updatedAt == updateTime)
        #expect(try await database.notes.fetch(id: note.id)?.updatedAt == updateTime)

        let retainedCompletedLink = try #require(await viewModel.setLinkedTask(id: note.id, taskId: completed.id))
        #expect(retainedCompletedLink.taskId == completed.id)
        #expect(viewModel.linkableTasks.map(\.id) == [firstActive.id, secondActive.id, completed.id])
        #expect(viewModel.linkableTasks.filter { $0.id == completed.id }.count == 1)

        try await database.tasks.delete(id: completed.id)
        await waitForViewModel(viewModel) {
            $0.allNotes.first(where: { $0.id == note.id })?.taskId == nil
                && !$0.allTasks.contains(where: { $0.id == completed.id })
        }
        let detachedNote = try #require(viewModel.allNotes.first(where: { $0.id == note.id }))
        #expect(detachedNote.taskId == nil)
        #expect(viewModel.linkedTask(for: detachedNote) == nil)

        let relinked = try #require(await viewModel.setLinkedTask(id: note.id, taskId: secondActive.id))
        #expect(relinked.taskId == secondActive.id)
        let unlinked = try #require(await viewModel.setLinkedTask(id: note.id, taskId: nil))
        #expect(unlinked.taskId == nil)
        #expect(viewModel.linkedTask(for: unlinked) == nil)
    }

    @Test("deletion selects adjacent notes and external deletion reconciles selection")
    @MainActor
    func deletionAndSelectionReconciliation() async throws {
        let database = try AppDatabase.inMemory()
        let dates = (1...4).map { noteViewModelTestDate(1_700_000_400 - $0 * 10) }
        let notes = [
            Note(title: "First", createdAt: dates[0]),
            Note(title: "Second", createdAt: dates[1]),
            Note(title: "Third", createdAt: dates[2]),
            Note(title: "Fourth", createdAt: dates[3]),
        ]
        for note in notes {
            try await database.notes.create(note)
        }
        let viewModel = NotesViewModel(noteStore: database.notes, taskStore: database.tasks)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForViewModel(viewModel) { $0.allNotes.count == 4 }
        #expect(viewModel.allNotes.map(\.id) == notes.map(\.id))

        viewModel.selectNote(notes[1].id)
        await viewModel.deleteNote(id: notes[1].id)
        #expect(viewModel.selectedNoteId == notes[2].id)
        await waitForViewModel(viewModel) { !$0.allNotes.contains(where: { $0.id == notes[1].id }) }

        viewModel.selectNote(notes[3].id)
        await viewModel.deleteNote(id: notes[3].id)
        #expect(viewModel.selectedNoteId == notes[2].id)
        await waitForViewModel(viewModel) { !$0.allNotes.contains(where: { $0.id == notes[3].id }) }

        viewModel.selectNote(notes[2].id)
        await viewModel.deleteNote(id: notes[0].id)
        #expect(viewModel.selectedNoteId == notes[2].id)
        await waitForViewModel(viewModel) { !$0.allNotes.contains(where: { $0.id == notes[0].id }) }

        await viewModel.deleteNote(id: notes[2].id)
        #expect(viewModel.selectedNoteId == nil)
        #expect(viewModel.allNotes.isEmpty)
        #expect(try await database.notes.fetchAll().isEmpty)

        let externalNotes = [
            Note(title: "External first", createdAt: noteViewModelTestDate(1_700_000_500)),
            Note(title: "External selected", createdAt: noteViewModelTestDate(1_700_000_490)),
            Note(title: "External next", createdAt: noteViewModelTestDate(1_700_000_480)),
        ]
        for note in externalNotes {
            try await database.notes.create(note)
        }
        await waitForViewModel(viewModel) { $0.allNotes.count == 3 }
        viewModel.selectNote(externalNotes[1].id)
        try await database.notes.delete(id: externalNotes[1].id)
        await waitForViewModel(viewModel) {
            !$0.allNotes.contains(where: { $0.id == externalNotes[1].id })
                && $0.selectedNoteId == externalNotes[2].id
        }
        #expect(viewModel.selectedNote?.id == externalNotes[2].id)
        #expect(viewModel.errorMessage == nil)
    }
}

@MainActor
private func waitForViewModel(
    _ viewModel: NotesViewModel,
    until condition: (NotesViewModel) -> Bool
) async {
    for _ in 0..<200 {
        if condition(viewModel) { return }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for NotesViewModel state")
}
