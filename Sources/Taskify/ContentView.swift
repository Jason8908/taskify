import SwiftUI

struct ContentView: View {
    @Bindable var navigation: AppNavigationState
    let badgeStore: SidebarBadgeStore

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailContent
                .navigationTitle("")
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    navigation.presentQuickAdd()
                } label: {
                    Label("New Task", systemImage: "plus")
                }
                .help("New Task (⌘N)")
            }
        }
        .sheet(isPresented: $navigation.isQuickAddPresented) {
            QuickAddTaskSheet()
        }
        .frame(
            minWidth: TaskifyTheme.Layout.windowMinWidth,
            minHeight: TaskifyTheme.Layout.windowMinHeight
        )
    }

    private var sidebar: some View {
        List(AppSection.allCases, selection: $navigation.selectedSection) { section in
            SidebarRowView(
                section: section,
                badgeCount: badgeStore.badgeCount(for: section)
            )
            .tag(section)
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(
            min: TaskifyTheme.Layout.sidebarMinWidth,
            ideal: TaskifyTheme.Layout.sidebarIdealWidth,
            max: TaskifyTheme.Layout.sidebarMaxWidth
        )
    }

    @ViewBuilder
    private var detailContent: some View {
        switch navigation.selectedSection {
        case .today:
            TodayPlaceholderView(
                taskCount: badgeStore.counts.today,
                onQuickAdd: navigation.presentQuickAdd
            )
        case .calendar:
            CalendarPlaceholderView()
        case .tasks:
            TasksPlaceholderView(
                taskCount: badgeStore.counts.tasks,
                onQuickAdd: navigation.presentQuickAdd
            )
        case .notes:
            NotesPlaceholderView(noteCount: badgeStore.counts.notes)
        }
    }
}

private struct SidebarRowView: View {
    let section: AppSection
    let badgeCount: Int?

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Label(section.title, systemImage: section.systemImage)
                .font(TaskifyTheme.Typography.body)

            Spacer(minLength: TaskifyTheme.Spacing.xs)

            if let badgeCount {
                Text("\(badgeCount)")
                    .font(TaskifyTheme.Typography.sidebarBadge)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(badgeCount) items")
            }
        }
        .padding(.vertical, 2)
        .accessibilityHint("Shortcut \(section.shortcutLabel)")
    }
}
