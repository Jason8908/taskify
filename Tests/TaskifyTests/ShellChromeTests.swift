import AppKit
import SwiftUI
import Testing
@testable import Taskify

@Suite("ShellChrome")
struct ShellChromeTests {
    @Test("sidebar toggle copy reflects visibility and advertises shortcut")
    func sidebarToggleCopy() {
        #expect(ShellChromeCopy.sidebarToggleTitle(isSidebarVisible: true) == "Hide Sidebar")
        #expect(ShellChromeCopy.sidebarToggleTitle(isSidebarVisible: false) == "Show Sidebar")
        #expect(ShellChromeCopy.sidebarToggleHelp(isSidebarVisible: true) == "Hide Sidebar (⌃⌘S)")
        #expect(ShellChromeCopy.sidebarToggleHelp(isSidebarVisible: false) == "Show Sidebar (⌃⌘S)")
        #expect(ShellChromeCopy.keyboardShortcutsTitle == "Keyboard Shortcuts")
        #expect(ShellChromeCopy.keyboardShortcutsHelp == "Keyboard Shortcuts (⌘/)")
    }

    @Test("section icon colors use high-contrast Today ink in Light mode and semantic accents across appearances")
    func sectionIconColors() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            for section in AppSection.allCases {
                let actual = TaskifyTheme.Palette.resolve(
                    NSColor(ShellChromeCopy.sectionIconColor(for: section)),
                    for: appearance
                )
                let expectedToken = section == .today ? TaskifyTheme.Colors.todayText : section.accentColor
                let expected = TaskifyTheme.Palette.resolve(NSColor(expectedToken), for: appearance)
                #expect(abs(actual.red - expected.red) < 0.000001)
                #expect(abs(actual.green - expected.green) < 0.000001)
                #expect(abs(actual.blue - expected.blue) < 0.000001)
                #expect(abs(actual.alpha - expected.alpha) < 0.000001)
            }
        }
    }

    @Test("shell layout constants clear native macOS traffic lights in expanded and collapsed states")
    func shellLayoutClearance() {
        // macOS hiddenTitleBar traffic lights occupy roughly x: 14..68pt, y: 13..25pt.
        #expect(TaskifyTheme.Layout.sidebarRailWidth >= TaskifyTheme.Layout.sidebarMinWidth)
        #expect(TaskifyTheme.Layout.sidebarRailWidth <= TaskifyTheme.Layout.sidebarMaxWidth)
        #expect(TaskifyTheme.Layout.sidebarTrafficLightClearance >= 36)
        #expect(TaskifyTheme.Layout.collapsedChromeHeight >= 36)
        #expect(TaskifyTheme.Layout.collapsedExpandButtonLeading >= 76)
        #expect(TaskifyTheme.Layout.workspaceCanvasInset == 8)
    }
}
