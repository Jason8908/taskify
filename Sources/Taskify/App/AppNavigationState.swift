import Observation

@Observable @MainActor
final class AppNavigationState {
    var selectedSection: AppSection = .today
    var isQuickAddPresented: Bool = false

    init(selectedSection: AppSection = .today, isQuickAddPresented: Bool = false) {
        self.selectedSection = selectedSection
        self.isQuickAddPresented = isQuickAddPresented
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
}
