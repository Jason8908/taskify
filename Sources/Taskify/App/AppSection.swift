import SwiftUI

enum AppSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case today
    case calendar
    case tasks
    case notes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .calendar: "Calendar"
        case .tasks: "Tasks"
        case .notes: "Notes"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max"
        case .calendar: "calendar"
        case .tasks: "checklist"
        case .notes: "note.text"
        }
    }

    var shortcutCharacter: Character {
        switch self {
        case .today: "1"
        case .calendar: "2"
        case .tasks: "3"
        case .notes: "4"
        }
    }

    var shortcutLabel: String { "⌘\(shortcutCharacter)" }

    var keyEquivalent: KeyEquivalent { KeyEquivalent(shortcutCharacter) }

    var accentColor: Color {
        switch self {
        case .today: TaskifyTheme.Colors.today
        case .calendar: TaskifyTheme.Colors.calendar
        case .tasks: TaskifyTheme.Colors.tasks
        case .notes: TaskifyTheme.Colors.notes
        }
    }

    var accentFill: Color {
        switch self {
        case .today: TaskifyTheme.Colors.todayFill
        case .calendar: TaskifyTheme.Colors.calendarFill
        case .tasks: TaskifyTheme.Colors.tasksFill
        case .notes: TaskifyTheme.Colors.notesFill
        }
    }

    static func fromShortcut(_ character: Character) -> AppSection? {
        allCases.first { $0.shortcutCharacter == character }
    }
}
