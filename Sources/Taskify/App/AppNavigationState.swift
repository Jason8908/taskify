import Foundation
import Observation

@Observable @MainActor
final class AppNavigationState {
    var selectedSection: AppSection = .today
    var isQuickAddPresented: Bool = false
    var isQuickAddReminderPresented: Bool = false
    var quickAddReminderInitialDate: Date?
    var quickAddReminderInitialTaskId: UUID?
    var isSidebarVisible: Bool = true

    var isAnyModalPresented: Bool { isQuickAddPresented || isQuickAddReminderPresented }

    init(
        selectedSection: AppSection = .today,
        isQuickAddPresented: Bool = false,
        isSidebarVisible: Bool = true,
        isQuickAddReminderPresented: Bool = false,
        quickAddReminderInitialDate: Date? = nil,
        quickAddReminderInitialTaskId: UUID? = nil
    ) {
        self.selectedSection = selectedSection
        self.isQuickAddPresented = isQuickAddPresented
        self.isQuickAddReminderPresented = isQuickAddReminderPresented
        self.quickAddReminderInitialDate = quickAddReminderInitialDate
        self.quickAddReminderInitialTaskId = quickAddReminderInitialTaskId
        self.isSidebarVisible = isSidebarVisible
    }

    func select(_ section: AppSection) {
        selectedSection = section
    }

    func presentQuickAdd() {
        dismissQuickAddReminder()
        isQuickAddPresented = true
    }

    func dismissQuickAdd() {
        isQuickAddPresented = false
    }

    func presentQuickAddReminder(initialDate: Date? = nil, taskId: UUID? = nil) {
        isQuickAddPresented = false
        quickAddReminderInitialDate = initialDate
        quickAddReminderInitialTaskId = taskId
        isQuickAddReminderPresented = true
    }

    func dismissQuickAddReminder() {
        quickAddReminderInitialDate = nil
        quickAddReminderInitialTaskId = nil
        isQuickAddReminderPresented = false
    }

    func toggleSidebar() {
        isSidebarVisible.toggle()
    }
}
