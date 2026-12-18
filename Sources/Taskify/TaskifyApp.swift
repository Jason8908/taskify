import AppKit
import SwiftUI

@main
struct TaskifyApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        WindowGroup("Taskify") {
            ContentView()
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
