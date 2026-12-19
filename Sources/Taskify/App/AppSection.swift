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

    static func fromShortcut(_ character: Character) -> AppSection? {
        allCases.first { $0.shortcutCharacter == character }
    }
}
