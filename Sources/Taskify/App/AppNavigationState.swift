import Foundation
import Observation

enum CalendarNavigationCommand: Equatable, Hashable, Sendable {
    case previousMonth
    case nextMonth
    case jumpToToday
}

struct CalendarNavigationSignal: Identifiable, Equatable, Hashable, Sendable {
    let id: UUID
    let command: CalendarNavigationCommand
}

@Observable @MainActor
final class AppNavigationState {
    var selectedSection: AppSection = .today
    var isQuickAddPresented: Bool = false
    var isQuickAddReminderPresented: Bool = false
    var isKeyboardShortcutsPresented: Bool = false
    var quickAddReminderInitialDate: Date?
    var quickAddReminderInitialTaskId: UUID?
    var isSidebarVisible: Bool = true

    var pendingNewNoteRequestID: UUID? = nil
    var pendingNotesSearchFocusID: UUID? = nil
    var pendingCalendarNavigation: CalendarNavigationSignal? = nil

    var isAnyModalPresented: Bool {
        isQuickAddPresented || isQuickAddReminderPresented || isKeyboardShortcutsPresented
    }

    var canFocusNotesSearch: Bool { selectedSection == .notes && !isAnyModalPresented }
    var canNavigateCalendar: Bool { selectedSection == .calendar && !isAnyModalPresented }

    init(
        selectedSection: AppSection = .today,
        isQuickAddPresented: Bool = false,
        isSidebarVisible: Bool = true,
        isQuickAddReminderPresented: Bool = false,
        quickAddReminderInitialDate: Date? = nil,
        quickAddReminderInitialTaskId: UUID? = nil,
        isKeyboardShortcutsPresented: Bool = false
    ) {
        self.selectedSection = selectedSection
        self.isQuickAddPresented = isQuickAddPresented
        self.isQuickAddReminderPresented = isQuickAddReminderPresented
        self.quickAddReminderInitialDate = quickAddReminderInitialDate
        self.quickAddReminderInitialTaskId = quickAddReminderInitialTaskId
        self.isSidebarVisible = isSidebarVisible
        self.isKeyboardShortcutsPresented = isKeyboardShortcutsPresented
    }

    func select(_ section: AppSection) {
        dismissActiveModal()
        selectedSection = section
    }

    func presentQuickAdd() {
        dismissQuickAddReminder()
        isKeyboardShortcutsPresented = false
        isQuickAddPresented = true
    }

    func dismissQuickAdd() {
        isQuickAddPresented = false
    }

    func presentQuickAddReminder(initialDate: Date? = nil, taskId: UUID? = nil) {
        isQuickAddPresented = false
        isKeyboardShortcutsPresented = false
        quickAddReminderInitialDate = initialDate
        quickAddReminderInitialTaskId = taskId
        isQuickAddReminderPresented = true
    }

    func dismissQuickAddReminder() {
        quickAddReminderInitialDate = nil
        quickAddReminderInitialTaskId = nil
        isQuickAddReminderPresented = false
    }

    func presentKeyboardShortcuts() {
        dismissQuickAdd()
        dismissQuickAddReminder()
        isKeyboardShortcutsPresented = true
    }

    func dismissKeyboardShortcuts() {
        isKeyboardShortcutsPresented = false
    }

    func toggleKeyboardShortcuts() {
        if isKeyboardShortcutsPresented {
            dismissKeyboardShortcuts()
        } else {
            presentKeyboardShortcuts()
        }
    }

    @discardableResult
    func dismissActiveModal() -> Bool {
        guard isAnyModalPresented else { return false }
        if isQuickAddReminderPresented {
            dismissQuickAddReminder()
        }
        dismissQuickAdd()
        dismissKeyboardShortcuts()
        return true
    }

    func requestNewNote() {
        dismissActiveModal()
        selectedSection = .notes
        pendingNewNoteRequestID = UUID()
    }

    @discardableResult
    func consumeNewNoteRequest(_ id: UUID) -> Bool {
        guard pendingNewNoteRequestID == id else { return false }
        pendingNewNoteRequestID = nil
        return true
    }

    func requestFocusNotesSearch() {
        guard canFocusNotesSearch else { return }
        pendingNotesSearchFocusID = UUID()
    }

    @discardableResult
    func consumeNotesSearchFocus(_ id: UUID) -> Bool {
        guard pendingNotesSearchFocusID == id else { return false }
        pendingNotesSearchFocusID = nil
        return true
    }

    func requestCalendarNavigation(_ command: CalendarNavigationCommand) {
        guard canNavigateCalendar else { return }
        pendingCalendarNavigation = CalendarNavigationSignal(id: UUID(), command: command)
    }

    func consumeCalendarNavigation(_ id: UUID) -> CalendarNavigationCommand? {
        guard let signal = pendingCalendarNavigation, signal.id == id else { return nil }
        pendingCalendarNavigation = nil
        return signal.command
    }

    func toggleSidebar() {
        isSidebarVisible.toggle()
    }
}
