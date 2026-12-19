import Observation

@Observable @MainActor
final class AppNavigationState {
    var selectedSection: AppSection = .today
    var isQuickAddPresented: Bool = false
    var isSidebarVisible: Bool = true

    init(
        selectedSection: AppSection = .today,
        isQuickAddPresented: Bool = false,
        isSidebarVisible: Bool = true
    ) {
        self.selectedSection = selectedSection
        self.isQuickAddPresented = isQuickAddPresented
        self.isSidebarVisible = isSidebarVisible
    }

    func select(_ section: AppSection) {
        selectedSection = section
    }

    func presentQuickAdd() {
        isQuickAddPresented = true
    }

    func dismissQuickAdd() {
        isQuickAddPresented = false
    }

    func toggleSidebar() {
        isSidebarVisible.toggle()
    }
}
