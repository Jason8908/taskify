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
        ZStack {
            workspaceShell
                .allowsHitTesting(!navigation.isQuickAddPresented)

            quickAddOverlay
                .allowsHitTesting(navigation.isQuickAddPresented)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.outerRail)
        .ignoresSafeArea(.container, edges: .top)
        .animation(TaskifyTheme.Animation.smooth, value: navigation.isSidebarVisible)
        .animation(TaskifyTheme.Animation.modal, value: navigation.isQuickAddPresented)
        .frame(
            minWidth: TaskifyTheme.Layout.windowMinWidth,
            minHeight: TaskifyTheme.Layout.windowMinHeight
        )
    }

    private var workspaceShell: some View {
        HStack(spacing: 0) {
            if navigation.isSidebarVisible {
                SidebarRailView(
                    selectedSection: navigation.selectedSection,
                    badgeCount: { badgeStore.badgeCount(for: $0) },
                    onSelectSection: { section in
                        navigation.select(section)
                    },
                    onToggleSidebar: toggleSidebar,
                    onNewTask: presentQuickAdd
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
    }

    private var quickAddOverlay: some View {
        GeometryReader { proxy in
            let topOffset = max(72, min(148, proxy.size.height * 0.19))

            ZStack(alignment: .top) {
                if navigation.isQuickAddPresented {
                    TaskifyTheme.Colors.modalScrim
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: dismissQuickAdd)
                        .transition(.opacity)

                    QuickAddTaskSheet(onDismiss: dismissQuickAdd)
                        .padding(.top, topOffset)
                        .transition(
                            .asymmetric(
                                insertion: .opacity
                                    .combined(with: .scale(scale: 0.96, anchor: .top))
                                    .combined(with: .offset(y: -8)),
                                removal: .opacity
                                    .combined(with: .scale(scale: 0.97, anchor: .top))
                            )
                        )
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
        .onKeyPress(.escape) {
            guard navigation.isQuickAddPresented else { return .ignored }
            dismissQuickAdd()
            return .handled
        }
    }

    private func toggleSidebar() {
        withAnimation(TaskifyTheme.Animation.smooth) {
            navigation.toggleSidebar()
        }
    }

    private func presentQuickAdd() {
        withAnimation(TaskifyTheme.Animation.modal) {
            navigation.presentQuickAdd()
        }
    }

    private func dismissQuickAdd() {
        withAnimation(TaskifyTheme.Animation.modal) {
            navigation.dismissQuickAdd()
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
