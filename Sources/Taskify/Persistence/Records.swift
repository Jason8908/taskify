import Foundation
import GRDB

extension TaskItem: TableRecord, FetchableRecord, PersistableRecord {
    static let databaseTableName = "tasks"

    enum Columns: String, CodingKey, ColumnExpression {
        case id
        case title
        case details
        case status
        case priority
        case dueAt
        case completedAt
        case sortOrder
        case createdAt
        case updatedAt
    }
}

extension Note: TableRecord, FetchableRecord, PersistableRecord {
    static let databaseTableName = "notes"

    enum Columns: String, CodingKey, ColumnExpression {
        case id
        case title
        case body
        case taskId
        case createdAt
        case updatedAt
    }
}

extension Reminder: TableRecord, FetchableRecord, PersistableRecord {
    static let databaseTableName = "reminders"

    enum Columns: String, CodingKey, ColumnExpression {
        case id
        case taskId
        case title
        case remindAt
        case firedAt
        case isDismissed
        case createdAt
    }
}

extension TaskStatus: DatabaseValueConvertible {
    var databaseValue: DatabaseValue {
        rawValue.databaseValue
    }

    static func fromDatabaseValue(_ dbValue: DatabaseValue) -> TaskStatus? {
        String.fromDatabaseValue(dbValue).flatMap(TaskStatus.init(rawValue:))
    }
}

extension TaskPriority: DatabaseValueConvertible {
    var databaseValue: DatabaseValue {
        rawValue.databaseValue
    }

    static func fromDatabaseValue(_ dbValue: DatabaseValue) -> TaskPriority? {
        Int.fromDatabaseValue(dbValue).flatMap(TaskPriority.init(rawValue:))
    }
}
