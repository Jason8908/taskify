import SwiftUI
import Testing
@testable import Taskify

@Suite("AppSection")
struct AppSectionTests {
    @Test("sections expose ordered labels, symbols, shortcuts, and identifiers")
    func sectionMetadata() {
        let sections = AppSection.allCases
        #expect(sections == [.today, .calendar, .tasks, .notes])
        #expect(sections.map(\.id) == ["today", "calendar", "tasks", "notes"])
        #expect(sections.map(\.title) == ["Today", "Calendar", "Tasks", "Notes"])
        #expect(sections.map(\.systemImage) == ["sun.max", "calendar", "checklist", "note.text"])
        #expect(sections.map(\.shortcutCharacter) == ["1", "2", "3", "4"])
        #expect(sections.map(\.shortcutLabel) == ["⌘1", "⌘2", "⌘3", "⌘4"])
        #expect(sections.map(\.keyEquivalent) == [KeyEquivalent("1"), KeyEquivalent("2"), KeyEquivalent("3"), KeyEquivalent("4")])
    }

    @Test("shortcut lookup recognizes only the section number keys")
    func shortcutLookup() {
        #expect(AppSection.fromShortcut("1") == .today)
        #expect(AppSection.fromShortcut("2") == .calendar)
        #expect(AppSection.fromShortcut("3") == .tasks)
        #expect(AppSection.fromShortcut("4") == .notes)
        #expect(AppSection.fromShortcut("0") == nil)
        #expect(AppSection.fromShortcut("a") == nil)
    }

    @Test("navigation state selects sections, toggles sidebar, and presents or dismisses quick add")
    @MainActor
    func navigationState() {
        let state = AppNavigationState()
        #expect(state.selectedSection == .today)
        #expect(!state.isQuickAddPresented)
        #expect(state.isSidebarVisible)

        state.select(.notes)
        state.presentQuickAdd()
        #expect(state.selectedSection == .notes)
        #expect(state.isQuickAddPresented)

        state.dismissQuickAdd()
        #expect(!state.isQuickAddPresented)

        state.toggleSidebar()
        #expect(!state.isSidebarVisible)
        state.toggleSidebar()
        #expect(state.isSidebarVisible)

        let initialized = AppNavigationState(
            selectedSection: .calendar,
            isQuickAddPresented: true,
            isSidebarVisible: false
        )
        #expect(initialized.selectedSection == .calendar)
        #expect(initialized.isQuickAddPresented)
        #expect(!initialized.isSidebarVisible)
    }
}
