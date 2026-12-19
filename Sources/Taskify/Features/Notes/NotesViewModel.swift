import Foundation
import Observation

@Observable @MainActor
final class NotesViewModel {
    private(set) var allNotes: [Note] = []
    private(set) var allTasks: [TaskItem] = []
    var searchQuery = ""
    var selectedNoteId: UUID?
    private(set) var errorMessage: String?

    @ObservationIgnored private let noteStore: any NoteStoreProtocol
    @ObservationIgnored private let taskStore: any TaskStoreProtocol
    @ObservationIgnored private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private var noteObservation: Task<Void, Never>?
    @ObservationIgnored private var taskObservation: Task<Void, Never>?
    @ObservationIgnored private var pendingCreatedNoteId: UUID?
    @ObservationIgnored private var ignoredPendingNoteSnapshot = false

    init(
        noteStore: any NoteStoreProtocol,
        taskStore: any TaskStoreProtocol,
        nowProvider: @escaping @Sendable () -> Date = Date.init
    ) {
        self.noteStore = noteStore
        self.taskStore = taskStore
        self.nowProvider = nowProvider
    }

    // MARK: Observation

    func startObserving() {
        stopObserving()

        let noteStream = noteStore.observeAll()
        noteObservation = Task { [weak self] in
            do {
                for try await notes in noteStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.applyNoteSnapshot(notes)
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }

        let taskStream = taskStore.observeAll()
        taskObservation = Task { [weak self] in
            do {
                for try await tasks in taskStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.allTasks = tasks
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }
    }

    func stopObserving() {
        noteObservation?.cancel()
        taskObservation?.cancel()
        noteObservation = nil
        taskObservation = nil
        pendingCreatedNoteId = nil
        ignoredPendingNoteSnapshot = false
    }

    func refresh() async {
        do {
            async let notes = noteStore.fetchAll()
            async let tasks = taskStore.fetchAll()
            let (fetchedNotes, fetchedTasks) = try await (notes, tasks)
            applyNoteSnapshot(fetchedNotes)
            allTasks = fetchedTasks
            errorMessage = nil
        } catch {
            errorMessage = "Could not load notes. Please try again."
        }
    }

    // MARK: Derived state

    var filteredNotes: [Note] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = query.isEmpty
            ? allNotes
            : allNotes.filter {
                $0.title.localizedCaseInsensitiveContains(query)
                    || $0.body.localizedCaseInsensitiveContains(query)
            }
        return Self.sortedNotes(notes)
    }

    var totalCount: Int { allNotes.count }
    var filteredCount: Int { filteredNotes.count }
    var isSearching: Bool { !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var selectedNote: Note? { allNotes.first { $0.id == selectedNoteId } }

    func linkedTask(for note: Note) -> TaskItem? {
        guard let taskId = note.taskId else { return nil }
        return allTasks.first { $0.id == taskId }
    }

    var linkableTasks: [TaskItem] {
        linkableTasks(for: selectedNote)
    }

    func linkableTasks(for note: Note?) -> [TaskItem] {
        var tasks = allTasks.filter { $0.status != .done }
        if let taskId = note?.taskId,
           !tasks.contains(where: { $0.id == taskId }),
           let completedTask = allTasks.first(where: { $0.id == taskId && $0.status == .done }) {
            tasks.append(completedTask)
        }
        return tasks
    }

    // MARK: Selection and search

    func selectNote(_ id: UUID?) {
        selectedNoteId = id
    }

    func clearSelection() {
        selectedNoteId = nil
    }

    func clearSearch() {
        searchQuery = ""
    }

    // MARK: Creation and editing

    @discardableResult
    func createNote(title: String = "", body: String = "", taskId: UUID? = nil) async -> Note? {
        let now = nowProvider()
        let note = Note(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            body: body,
            taskId: taskId,
            createdAt: now,
            updatedAt: now)
        do {
            let created = try await noteStore.create(note)
            let alreadyObserved = allNotes.contains(where: { $0.id == created.id })
            if !alreadyObserved {
                allNotes = Self.sortedNotes(allNotes + [created])
            }
            selectedNoteId = created.id
            pendingCreatedNoteId = noteObservation != nil && !alreadyObserved ? created.id : nil
            ignoredPendingNoteSnapshot = false
            errorMessage = nil
            return created
        } catch {
            errorMessage = "Could not save note. Please try again."
            return nil
        }
    }

    @discardableResult
    func updateTitle(id: UUID, title: String) async -> Note? {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var note = await noteForEditing(id: id) else { return nil }
        guard note.title != normalizedTitle else {
            errorMessage = nil
            return note
        }
        note.title = normalizedTitle
        return await saveUpdatedNote(note)
    }

    @discardableResult
    func updateBody(id: UUID, body: String) async -> Note? {
        guard var note = await noteForEditing(id: id) else { return nil }
        guard note.body != body else {
            errorMessage = nil
            return note
        }
        note.body = body
        return await saveUpdatedNote(note)
    }

    @discardableResult
    func setLinkedTask(id: UUID, taskId: UUID?) async -> Note? {
        guard var note = await noteForEditing(id: id) else { return nil }
        guard note.taskId != taskId else {
            errorMessage = nil
            return note
        }
        note.taskId = taskId
        return await saveUpdatedNote(note)
    }

    // MARK: Deletion

    func deleteNote(id: UUID) async {
        if selectedNoteId == id {
            let visibleNotes = filteredNotes
            let selectionNotes = visibleNotes.contains(where: { $0.id == id }) ? visibleNotes : allNotes
            let remainingIds = Set(selectionNotes.filter { $0.id != id }.map(\.id))
            selectedNoteId = Self.adjacentNoteId(to: id, in: selectionNotes, remainingIds: remainingIds)
        }

        do {
            try await noteStore.delete(id: id)
            allNotes.removeAll { $0.id == id }
            errorMessage = nil
        } catch {
            errorMessage = "Could not delete note. Please try again."
        }
    }

    private func noteForEditing(id: UUID) async -> Note? {
        if let note = allNotes.first(where: { $0.id == id }) { return note }
        do {
            guard let note = try await noteStore.fetch(id: id) else {
                errorMessage = "Note could not be found."
                return nil
            }
            return note
        } catch {
            errorMessage = "Could not load note. Please try again."
            return nil
        }
    }

    private func saveUpdatedNote(_ note: Note) async -> Note? {
        do {
            let saved = try await noteStore.update(note, at: nowProvider())
            if let index = allNotes.firstIndex(where: { $0.id == saved.id }) {
                allNotes[index] = saved
            } else {
                allNotes.append(saved)
            }
            allNotes = Self.sortedNotes(allNotes)
            errorMessage = nil
            return saved
        } catch {
            errorMessage = "Could not save note. Please try again."
            return nil
        }
    }

    private func applyNoteSnapshot(_ notes: [Note]) {
        let previousVisibleNotes = filteredNotes
        allNotes = Self.sortedNotes(notes)

        if let pendingCreatedNoteId {
            if allNotes.contains(where: { $0.id == pendingCreatedNoteId }) {
                self.pendingCreatedNoteId = nil
                ignoredPendingNoteSnapshot = false
            } else if selectedNoteId == pendingCreatedNoteId && !ignoredPendingNoteSnapshot {
                ignoredPendingNoteSnapshot = true
                return
            } else {
                self.pendingCreatedNoteId = nil
                ignoredPendingNoteSnapshot = false
            }
        }

        guard let selectedNoteId,
              !allNotes.contains(where: { $0.id == selectedNoteId }) else { return }
        self.selectedNoteId = Self.adjacentNoteId(
            to: selectedNoteId,
            in: previousVisibleNotes,
            remainingIds: Set(allNotes.map(\.id)))
    }

    private static func adjacentNoteId(to id: UUID, in notes: [Note], remainingIds: Set<UUID>) -> UUID? {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return nil }
        for note in notes.dropFirst(index + 1) where remainingIds.contains(note.id) {
            return note.id
        }
        for note in notes[..<index].reversed() where remainingIds.contains(note.id) {
            return note.id
        }
        return nil
    }

    private static func sortedNotes(_ notes: [Note]) -> [Note] {
        notes.sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}
