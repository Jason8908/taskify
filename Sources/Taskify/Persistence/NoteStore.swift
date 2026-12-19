import Foundation
import GRDB

protocol NoteStoreProtocol: Sendable {
    @discardableResult func create(_ note: Note) async throws -> Note
    @discardableResult func update(_ note: Note, at now: Date) async throws -> Note
    func delete(id: UUID) async throws
    func fetch(id: UUID) async throws -> Note?
    func fetchAll() async throws -> [Note]
    func fetchForTask(taskId: UUID) async throws -> [Note]
    func search(query: String) async throws -> [Note]
    func observeAll() -> AsyncThrowingStream<[Note], Error>
    func observeForTask(taskId: UUID) -> AsyncThrowingStream<[Note], Error>
}

extension NoteStoreProtocol {
    @discardableResult
    func update(_ note: Note, at now: Date = Date()) async throws -> Note {
        try await update(note, at: now)
    }
}

struct SQLiteNoteStore: NoteStoreProtocol {
    private let dbWriter: any DatabaseWriter

    init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    @discardableResult
    func create(_ note: Note) async throws -> Note {
        try await dbWriter.write { db in
            try note.insert(db)
            return note
        }
    }

    @discardableResult
    func update(_ note: Note, at now: Date) async throws -> Note {
        var noteToUpdate = note
        noteToUpdate.updatedAt = now
        let updatedNote = noteToUpdate
        return try await dbWriter.write { db in
            guard try Note.exists(db, key: updatedNote.id) else {
                throw StoreError.notFound(updatedNote.id)
            }
            try updatedNote.update(db)
            return updatedNote
        }
    }

    func delete(id: UUID) async throws {
        try await dbWriter.write { db in
            _ = try Note.deleteOne(db, key: id)
        }
    }

    func fetch(id: UUID) async throws -> Note? {
        try await dbWriter.read { db in
            try Note.fetchOne(db, key: id)
        }
    }

    func fetchAll() async throws -> [Note] {
        try await dbWriter.read { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func fetchForTask(taskId: UUID) async throws -> [Note] {
        try await dbWriter.read { db in
            try Self.forTaskRequest(taskId: taskId).fetchAll(db)
        }
    }

    func search(query: String) async throws -> [Note] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            return try await fetchAll()
        }
        let escapedQuery = trimmedQuery
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
        let pattern = "%\(escapedQuery)%"
        return try await dbWriter.read { db in
            try Note.fetchAll(
                db,
                sql: """
                    SELECT * FROM notes
                    WHERE title LIKE ? ESCAPE '\\' OR body LIKE ? ESCAPE '\\'
                    ORDER BY updatedAt DESC, createdAt DESC
                    """,
                arguments: [pattern, pattern])
        }
    }

    func observeAll() -> AsyncThrowingStream<[Note], Error> {
        observeValue(in: dbWriter) { db in
            try Self.allRequest().fetchAll(db)
        }
    }

    func observeForTask(taskId: UUID) -> AsyncThrowingStream<[Note], Error> {
        observeValue(in: dbWriter) { db in
            try Self.forTaskRequest(taskId: taskId).fetchAll(db)
        }
    }

    private static func allRequest() -> QueryInterfaceRequest<Note> {
        Note.order(Note.Columns.updatedAt.desc, Note.Columns.createdAt.desc)
    }

    private static func forTaskRequest(taskId: UUID) -> QueryInterfaceRequest<Note> {
        Note
            .filter(Note.Columns.taskId == taskId)
            .order(Note.Columns.updatedAt.desc, Note.Columns.createdAt.desc)
    }
}
