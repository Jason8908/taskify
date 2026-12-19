import Foundation

struct Note: Sendable, Equatable, Identifiable, Codable {
    var id: UUID
    var title: String
    var body: String
    var taskId: UUID?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        body: String = "",
        taskId: UUID? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.taskId = taskId
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
