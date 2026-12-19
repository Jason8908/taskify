import Foundation

/// A section of the keyboard shortcut catalog.
enum KeyboardShortcutGroup: String, CaseIterable, Identifiable, Hashable, Sendable {
    case navigation
    case create
    case views

    var id: String { rawValue }

    var title: String {
        switch self {
        case .navigation: "Navigation"
        case .create: "Create"
        case .views: "Views"
        }
    }
}

struct KeyboardShortcutItem: Identifiable, Hashable, Sendable {
    let id: String
    let group: KeyboardShortcutGroup
    let title: String
    let detail: String?
    let keycap: String
}

struct KeyboardShortcutSection: Identifiable, Hashable, Sendable {
    let group: KeyboardShortcutGroup
    let items: [KeyboardShortcutItem]

    var id: KeyboardShortcutGroup { group }
}

enum KeyboardShortcutCatalog {
    static let all: [KeyboardShortcutItem] = [
        KeyboardShortcutItem(id: "today", group: .navigation, title: AppSection.today.title, detail: nil, keycap: AppSection.today.shortcutLabel),
        KeyboardShortcutItem(id: "calendar", group: .navigation, title: AppSection.calendar.title, detail: nil, keycap: AppSection.calendar.shortcutLabel),
        KeyboardShortcutItem(id: "tasks", group: .navigation, title: AppSection.tasks.title, detail: nil, keycap: AppSection.tasks.shortcutLabel),
        KeyboardShortcutItem(id: "notes", group: .navigation, title: AppSection.notes.title, detail: nil, keycap: AppSection.notes.shortcutLabel),
        KeyboardShortcutItem(id: "toggle-sidebar", group: .navigation, title: "Toggle Sidebar", detail: nil, keycap: "⌃⌘S"),
        KeyboardShortcutItem(id: "keyboard-shortcuts", group: .navigation, title: "Keyboard Shortcuts", detail: nil, keycap: "⌘/"),
        KeyboardShortcutItem(id: "new-task", group: .create, title: "New Task", detail: nil, keycap: "⌘N"),
        KeyboardShortcutItem(id: "new-reminder", group: .create, title: "New Reminder", detail: nil, keycap: "⇧⌘R"),
        KeyboardShortcutItem(id: "new-note", group: .create, title: "New Note", detail: nil, keycap: "⇧⌘N"),
        KeyboardShortcutItem(id: "search-notes", group: .views, title: "Search Notes", detail: "Notes", keycap: "⌘F"),
        KeyboardShortcutItem(id: "previous-month", group: .views, title: "Previous Month", detail: "Calendar", keycap: "⌘["),
        KeyboardShortcutItem(id: "next-month", group: .views, title: "Next Month", detail: "Calendar", keycap: "⌘]"),
        KeyboardShortcutItem(id: "jump-to-today", group: .views, title: "Jump to Today", detail: "Calendar", keycap: "⌘T"),
        KeyboardShortcutItem(id: "dismiss-modal-or-inspector", group: .views, title: "Dismiss Modal or Inspector", detail: nil, keycap: "Esc"),
    ]

    static func items(in group: KeyboardShortcutGroup) -> [KeyboardShortcutItem] {
        all.filter { $0.group == group }
    }

    static let sections: [KeyboardShortcutSection] = KeyboardShortcutGroup.allCases.map { group in
        KeyboardShortcutSection(group: group, items: items(in: group))
    }
}
