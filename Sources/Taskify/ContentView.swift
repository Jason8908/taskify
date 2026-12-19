import SwiftUI

struct ContentView<DetailContent: View>: View {
    @Bindable var navigation: AppNavigationState
    let badgeStore: SidebarBadgeStore
    private let detailContent: (AppSection) -> DetailContent

    init(
        navigation: AppNavigationState,
        badgeStore: SidebarBadgeStore,
        @ViewBuilder detailContent: @escaping (AppSection) -> DetailContent
    ) {
        self.navigation = navigation
        self.badgeStore = badgeStore
        self.detailContent = detailContent
    }

    var body: some View {
        HStack(spacing: 0) {
            if navigation.isSidebarVisible {
                SidebarRailView(
                    selectedSection: navigation.selectedSection,
                    badgeCount: { badgeStore.badgeCount(for: $0) },
                    onSelectSection: { section in
                        navigation.select(section)
                    },
                    onToggleSidebar: toggleSidebar,
                    onNewTask: { navigation.presentQuickAdd() }
                )
                .transition(.move(edge: .leading).combined(with: .opacity))
            }

            WorkspaceCanvasContainer(
                isSidebarVisible: navigation.isSidebarVisible,
                onExpandSidebar: toggleSidebar
            ) {
                detailContent(navigation.selectedSection)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.outerRail)
        .ignoresSafeArea(.container, edges: .top)
        .animation(TaskifyTheme.Animation.smooth, value: navigation.isSidebarVisible)
        .sheet(isPresented: $navigation.isQuickAddPresented) {
            QuickAddTaskSheet()
        }
        .frame(
            minWidth: TaskifyTheme.Layout.windowMinWidth,
            minHeight: TaskifyTheme.Layout.windowMinHeight
        )
    }

    private func toggleSidebar() {
        withAnimation(TaskifyTheme.Animation.smooth) {
            navigation.toggleSidebar()
        }
    }
}

extension ContentView where DetailContent == DefaultSectionDetailView {
    init(navigation: AppNavigationState, badgeStore: SidebarBadgeStore) {
        self.init(navigation: navigation, badgeStore: badgeStore) { section in
            DefaultSectionDetailView(section: section)
        }
    }
}

struct DefaultSectionDetailView: View {
    let section: AppSection

    var body: some View {
        switch section {
        case .today:
            TodaySectionView()
        case .calendar:
            CalendarPlaceholderView()
        case .tasks:
            TasksSectionView()
        case .notes:
            NotesSectionView()
        }
    }
}
