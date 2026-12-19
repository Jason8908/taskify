import Foundation
import Testing
@testable import Taskify

@Suite("KeyboardShortcuts")
struct KeyboardShortcutsTests {
    @Test("catalog groups shortcuts in order with unique identifiers and keycaps")
    func catalog() {
        let expected = [
            KeyboardShortcutItem(id: "today", group: .navigation, title: "Today", detail: nil, keycap: "⌘1"),
            KeyboardShortcutItem(id: "calendar", group: .navigation, title: "Calendar", detail: nil, keycap: "⌘2"),
            KeyboardShortcutItem(id: "tasks", group: .navigation, title: "Tasks", detail: nil, keycap: "⌘3"),
            KeyboardShortcutItem(id: "notes", group: .navigation, title: "Notes", detail: nil, keycap: "⌘4"),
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

        #expect(KeyboardShortcutGroup.allCases == [.navigation, .create, .views])
        #expect(KeyboardShortcutGroup.allCases.map(\.title) == ["Navigation", "Create", "Views"])
        #expect(KeyboardShortcutGroup.allCases.map(\.id) == ["navigation", "create", "views"])
        #expect(KeyboardShortcutCatalog.all == expected)
        #expect(Set(KeyboardShortcutCatalog.all.map(\.id)).count == expected.count)
        #expect(Set(KeyboardShortcutCatalog.all.map(\.keycap)).count == expected.count)
        #expect(KeyboardShortcutCatalog.sections == [
            KeyboardShortcutSection(group: .navigation, items: Array(expected[0..<6])),
            KeyboardShortcutSection(group: .create, items: Array(expected[6..<9])),
            KeyboardShortcutSection(group: .views, items: Array(expected[9..<14])),
        ])
        #expect(KeyboardShortcutGroup.allCases.map(KeyboardShortcutCatalog.items(in:)) == KeyboardShortcutCatalog.sections.map(\.items))

        let sectionItems = KeyboardShortcutCatalog.items(in: .navigation).prefix(AppSection.allCases.count)
        #expect(Array(sectionItems).map(\.title) == AppSection.allCases.map(\.title))
        #expect(Array(sectionItems).map(\.keycap) == AppSection.allCases.map(\.shortcutLabel))
    }

    @Test("modal presentation remains exclusive and active modal dismissal clears its state")
    @MainActor
    func modalExclusivityAndDismissal() {
        let state = AppNavigationState()
        let reminderDate = Date(timeIntervalSince1970: 1_800_000_000)
        let taskID = UUID()

        let initializedWithShortcuts = AppNavigationState(
            selectedSection: .calendar,
            isQuickAddPresented: false,
            isSidebarVisible: true,
            isQuickAddReminderPresented: false,
            quickAddReminderInitialDate: nil,
            quickAddReminderInitialTaskId: nil,
            isKeyboardShortcutsPresented: true)
        #expect(initializedWithShortcuts.isKeyboardShortcutsPresented)
        #expect(initializedWithShortcuts.isAnyModalPresented)

        state.presentQuickAdd()
        #expect(state.isQuickAddPresented)
        #expect(!state.isQuickAddReminderPresented)
        #expect(!state.isKeyboardShortcutsPresented)
        #expect(state.dismissActiveModal())
        #expect(!state.isQuickAddPresented)
        #expect(!state.dismissActiveModal())

        state.presentQuickAddReminder(initialDate: reminderDate, taskId: taskID)
        #expect(!state.isQuickAddPresented)
        #expect(state.isQuickAddReminderPresented)
        #expect(!state.isKeyboardShortcutsPresented)
        #expect(state.quickAddReminderInitialDate == reminderDate)
        #expect(state.quickAddReminderInitialTaskId == taskID)

        state.presentKeyboardShortcuts()
        #expect(!state.isQuickAddPresented)
        #expect(!state.isQuickAddReminderPresented)
        #expect(state.isKeyboardShortcutsPresented)
        #expect(state.quickAddReminderInitialDate == nil)
        #expect(state.quickAddReminderInitialTaskId == nil)
        #expect(state.isAnyModalPresented)

        state.toggleKeyboardShortcuts()
        #expect(!state.isKeyboardShortcutsPresented)
        #expect(!state.isAnyModalPresented)
        state.toggleKeyboardShortcuts()
        #expect(state.isKeyboardShortcutsPresented)

        #expect(state.dismissActiveModal())
        #expect(!state.isKeyboardShortcutsPresented)
        #expect(!state.dismissActiveModal())

        state.presentKeyboardShortcuts()
        state.presentQuickAddReminder(initialDate: reminderDate, taskId: taskID)
        #expect(!state.isKeyboardShortcutsPresented)
        #expect(state.isQuickAddReminderPresented)
        #expect(state.dismissActiveModal())
        #expect(!state.isQuickAddReminderPresented)
        #expect(state.quickAddReminderInitialDate == nil)
        #expect(state.quickAddReminderInitialTaskId == nil)
        #expect(!state.isAnyModalPresented)
    }

    @Test("selecting a section dismisses every supported modal")
    @MainActor
    func selectingDismissesActiveModal() {
        let taskQuickAdd = AppNavigationState()
        taskQuickAdd.presentQuickAdd()
        taskQuickAdd.select(.notes)
        #expect(taskQuickAdd.selectedSection == .notes)
        #expect(!taskQuickAdd.isAnyModalPresented)

        let reminderQuickAdd = AppNavigationState()
        reminderQuickAdd.presentQuickAddReminder(initialDate: Date(), taskId: UUID())
        reminderQuickAdd.select(.tasks)
        #expect(reminderQuickAdd.selectedSection == .tasks)
        #expect(!reminderQuickAdd.isAnyModalPresented)
        #expect(reminderQuickAdd.quickAddReminderInitialDate == nil)
        #expect(reminderQuickAdd.quickAddReminderInitialTaskId == nil)

        let shortcuts = AppNavigationState()
        shortcuts.presentKeyboardShortcuts()
        shortcuts.select(.calendar)
        #expect(shortcuts.selectedSection == .calendar)
        #expect(!shortcuts.isAnyModalPresented)
    }

    @Test("new note requests select Notes, dismiss modals, and are consumed once by matching ID")
    @MainActor
    func newNoteRequest() throws {
        let state = AppNavigationState()
        state.presentQuickAddReminder(initialDate: Date(), taskId: UUID())

        state.requestNewNote()
        let firstID = try #require(state.pendingNewNoteRequestID)
        #expect(state.selectedSection == .notes)
        #expect(!state.isAnyModalPresented)
        #expect(state.quickAddReminderInitialDate == nil)
        #expect(state.quickAddReminderInitialTaskId == nil)

        state.requestNewNote()
        let secondID = try #require(state.pendingNewNoteRequestID)
        #expect(secondID != firstID)
        #expect(!state.consumeNewNoteRequest(firstID))
        #expect(state.pendingNewNoteRequestID == secondID)
        #expect(state.consumeNewNoteRequest(secondID))
        #expect(state.pendingNewNoteRequestID == nil)
        #expect(!state.consumeNewNoteRequest(secondID))
    }

    @Test("notes search focus is gated to Notes without a modal and consumes only the matching request")
    @MainActor
    func notesSearchFocusRequest() throws {
        let state = AppNavigationState()
        state.requestFocusNotesSearch()
        #expect(state.pendingNotesSearchFocusID == nil)

        state.select(.notes)
        state.presentQuickAdd()
        state.requestFocusNotesSearch()
        #expect(!state.canFocusNotesSearch)
        #expect(state.pendingNotesSearchFocusID == nil)

        state.dismissQuickAdd()
        #expect(state.canFocusNotesSearch)
        state.requestFocusNotesSearch()
        let requestID = try #require(state.pendingNotesSearchFocusID)
        #expect(!state.consumeNotesSearchFocus(UUID()))
        #expect(state.pendingNotesSearchFocusID == requestID)
        #expect(state.consumeNotesSearchFocus(requestID))
        #expect(state.pendingNotesSearchFocusID == nil)
        #expect(!state.consumeNotesSearchFocus(requestID))

        state.presentKeyboardShortcuts()
        state.requestFocusNotesSearch()
        #expect(state.pendingNotesSearchFocusID == nil)
    }

    @Test("calendar navigation requests are gated and consumed once for every command")
    @MainActor
    func calendarNavigationRequests() throws {
        let commands: [CalendarNavigationCommand] = [.previousMonth, .nextMonth, .jumpToToday]
        let state = AppNavigationState()

        for command in commands {
            state.select(.today)
            state.requestCalendarNavigation(command)
            #expect(state.pendingCalendarNavigation == nil)

            state.select(.calendar)
            state.presentQuickAddReminder()
            state.requestCalendarNavigation(command)
            #expect(!state.canNavigateCalendar)
            #expect(state.pendingCalendarNavigation == nil)
            state.dismissQuickAddReminder()

            #expect(state.canNavigateCalendar)
            state.requestCalendarNavigation(command)
            let signal = try #require(state.pendingCalendarNavigation)
            #expect(signal.command == command)
            #expect(state.consumeCalendarNavigation(UUID()) == nil)
            #expect(state.pendingCalendarNavigation == signal)
            #expect(state.consumeCalendarNavigation(signal.id) == command)
            #expect(state.pendingCalendarNavigation == nil)
            #expect(state.consumeCalendarNavigation(signal.id) == nil)
        }

        state.presentKeyboardShortcuts()
        state.requestCalendarNavigation(.jumpToToday)
        #expect(state.pendingCalendarNavigation == nil)
    }
}
