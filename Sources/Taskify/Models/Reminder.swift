import Foundation

struct Reminder: Sendable, Equatable, Identifiable, Codable {
    var id: UUID
    var taskId: UUID?
    var title: String
    var remindAt: Date
    var firedAt: Date?
    var isDismissed: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        taskId: UUID? = nil,
        title: String,
        remindAt: Date,
        firedAt: Date? = nil,
        isDismissed: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.title = title
        self.remindAt = remindAt
        self.firedAt = firedAt
        self.isDismissed = isDismissed
        self.createdAt = createdAt
    }
}
