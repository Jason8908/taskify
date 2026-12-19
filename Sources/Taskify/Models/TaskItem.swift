import Foundation

enum TaskStatus: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case todo
    case inProgress
    case done
}

enum TaskPriority: Int, Sendable, Equatable, Hashable, Codable, CaseIterable, Comparable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct TaskItem: Sendable, Equatable, Identifiable, Codable {
    var id: UUID
    var title: String
    var details: String
    var status: TaskStatus
    var priority: TaskPriority
    var dueAt: Date?
    var completedAt: Date?
    var sortOrder: Int
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        details: String = "",
        status: TaskStatus = .todo,
        priority: TaskPriority = .none,
        dueAt: Date? = nil,
        completedAt: Date? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.details = details
        self.status = status
        self.priority = priority
        self.dueAt = dueAt
        self.completedAt = completedAt
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
