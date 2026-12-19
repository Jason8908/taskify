import AppKit
import SwiftUI

@main
struct TaskifyApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    private let database: AppDatabase
    @ViewState private var navigation = AppNavigationState()
    @ViewState private var badgeStore = SidebarBadgeStore()

    init() {
        do {
            database = try AppDatabase.openDefault()
        } catch {
            fatalError("Failed to open Taskify database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup("Taskify") {
            ContentView(navigation: navigation, badgeStore: badgeStore)
                .tint(TaskifyTheme.Colors.accent)
                .environment(\.appDatabase, database)
                .onAppear {
                    badgeStore.startObserving(database: database)
                }
                .onDisappear {
                    badgeStore.stopObserving()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(
            width: TaskifyTheme.Layout.defaultWindowWidth,
            height: TaskifyTheme.Layout.defaultWindowHeight
        )
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Task") {
                    navigation.presentQuickAdd()
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            CommandGroup(after: .sidebar) {
                Button(ShellChromeCopy.sidebarToggleTitle(isSidebarVisible: navigation.isSidebarVisible)) {
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        navigation.toggleSidebar()
                    }
                }
                .keyboardShortcut("s", modifiers: [.control, .command])
            }

            CommandMenu("Navigate") {
                ForEach(AppSection.allCases) { section in
                    Button(section.title) {
                        navigation.select(section)
                    }
                    .keyboardShortcut(section.keyEquivalent, modifiers: .command)
                }
            }
        }
    }
}

// SwiftPM executables launch without a bundle, so macOS treats them as background processes unless told otherwise.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }
}

private struct AppDatabaseEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppDatabase? = nil
}

extension EnvironmentValues {
    var appDatabase: AppDatabase? {
        get { self[AppDatabaseEnvironmentKey.self] }
        set { self[AppDatabaseEnvironmentKey.self] = newValue }
    }
}
