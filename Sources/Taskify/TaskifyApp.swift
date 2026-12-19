import AppKit
import SwiftUI

@main
struct TaskifyApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    private let database: AppDatabase

    init() {
        do {
            database = try AppDatabase.openDefault()
        } catch {
            fatalError("Failed to open Taskify database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup("Taskify") {
            ContentView()
                .environment(\.appDatabase, database)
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
