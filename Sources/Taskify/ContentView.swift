import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationSplitView {
            List {
                Label("Today", systemImage: "sun.max")
                Label("Calendar", systemImage: "calendar")
                Label("Tasks", systemImage: "checklist")
                Label("Notes", systemImage: "note.text")
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            Text("Taskify")
                .font(.largeTitle)
        }
        .frame(minWidth: 800, minHeight: 500)
    }
}
