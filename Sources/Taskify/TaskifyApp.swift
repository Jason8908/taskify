import AppKit
import SwiftUI

@main
struct TaskifyApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    private let database: AppDatabase
    @ViewState private var navigation = AppNavigationState()
    @ViewState private var badgeStore = SidebarBadgeStore()
    @ViewState private var reminderCoordinator: ReminderNotificationCoordinator

    init() {
        do {
            let openedDatabase = try AppDatabase.openDefault()
            database = openedDatabase
            _reminderCoordinator = ViewState(
                wrappedValue: ReminderNotificationCoordinator(
                    reminderStore: openedDatabase.reminders,
                    taskStore: openedDatabase.tasks))
        } catch {
            fatalError("Failed to open Taskify database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup("Taskify") {
            ContentView(navigation: navigation, badgeStore: badgeStore)
                .tint(TaskifyTheme.Colors.accent)
                .environment(\.appDatabase, database)
                .environment(\.reminderCoordinator, reminderCoordinator)
                .onAppear {
                    badgeStore.startObserving(database: database)
                    reminderCoordinator.start()
                }
                .onDisappear {
                    badgeStore.stopObserving()
                    reminderCoordinator.stop()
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
                    withAnimation(TaskifyTheme.Animation.modal) {
                        navigation.presentQuickAdd()
                    }
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("New Reminder") {
                    withAnimation(TaskifyTheme.Animation.modal) {
                        navigation.presentQuickAddReminder()
                    }
                }
                .keyboardShortcut("r", modifiers: [.shift, .command])

                Button("New Note") {
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        navigation.requestNewNote()
                    }
                }
                .keyboardShortcut("n", modifiers: [.shift, .command])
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
                        withAnimation(TaskifyTheme.Animation.quick) {
                            navigation.select(section)
                        }
                    }
                    .keyboardShortcut(section.keyEquivalent, modifiers: .command)
                }

                Divider()

                Button("Previous Month") {
                    navigation.requestCalendarNavigation(.previousMonth)
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!navigation.canNavigateCalendar)

                Button("Next Month") {
                    navigation.requestCalendarNavigation(.nextMonth)
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!navigation.canNavigateCalendar)

                Button("Jump to Today") {
                    navigation.requestCalendarNavigation(.jumpToToday)
                }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(!navigation.canNavigateCalendar)

                Divider()

                Button("Search Notes") {
                    navigation.requestFocusNotesSearch()
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!navigation.canFocusNotesSearch)
            }

            CommandGroup(replacing: .help) {
                Button("Keyboard Shortcuts") {
                    withAnimation(TaskifyTheme.Animation.modal) {
                        navigation.toggleKeyboardShortcuts()
                    }
                }
                .keyboardShortcut("/", modifiers: .command)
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

private struct ReminderCoordinatorEnvironmentKey: EnvironmentKey {
    static let defaultValue: ReminderNotificationCoordinator? = nil
}

extension EnvironmentValues {
    var appDatabase: AppDatabase? {
        get { self[AppDatabaseEnvironmentKey.self] }
        set { self[AppDatabaseEnvironmentKey.self] = newValue }
    }

    var reminderCoordinator: ReminderNotificationCoordinator? {
        get { self[ReminderCoordinatorEnvironmentKey.self] }
        set { self[ReminderCoordinatorEnvironmentKey.self] = newValue }
    }
}
