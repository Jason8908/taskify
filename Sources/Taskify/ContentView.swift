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
                .allowsHitTesting(!navigation.isAnyModalPresented)
                .environment(\.taskifyModalPresented, navigation.isAnyModalPresented)

            modalOverlay
                .allowsHitTesting(navigation.isAnyModalPresented)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.outerRail)
        .ignoresSafeArea(.container, edges: .top)
        .animation(TaskifyTheme.Animation.smooth, value: navigation.isSidebarVisible)
        .animation(TaskifyTheme.Animation.modal, value: navigation.isQuickAddPresented)
        .animation(TaskifyTheme.Animation.modal, value: navigation.isQuickAddReminderPresented)
        .animation(TaskifyTheme.Animation.modal, value: navigation.isKeyboardShortcutsPresented)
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
                        withAnimation(TaskifyTheme.Animation.quick) {
                            navigation.select(section)
                        }
                    },
                    onToggleSidebar: toggleSidebar,
                    onNewTask: presentQuickAdd,
                    onShowKeyboardShortcuts: toggleKeyboardShortcuts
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

    private var modalOverlay: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            let quickAddTopOffset = max(
                44,
                min(148, height * (height < 560 ? 0.14 : 0.19))
            )
            let modalTransition = AnyTransition.asymmetric(
                insertion: .opacity
                    .combined(with: .scale(scale: 0.96, anchor: .top))
                    .combined(with: .offset(y: -8)),
                removal: .opacity
                    .combined(with: .scale(scale: 0.97, anchor: .top))
            )

            ZStack(alignment: .top) {
                if navigation.isAnyModalPresented {
                    TaskifyTheme.Colors.modalScrim
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: dismissActiveModal)
                        .transition(.opacity)
                }

                if navigation.isQuickAddPresented {
                    QuickAddTaskSheet(onDismiss: dismissQuickAdd)
                        .padding(.top, quickAddTopOffset)
                        .transition(modalTransition)
                }

                if navigation.isQuickAddReminderPresented {
                    QuickAddReminderModal(
                        initialDraft: quickAddReminderInitialDraft,
                        onDismiss: dismissQuickAddReminder
                    )
                    .padding(.top, quickAddTopOffset)
                    .transition(modalTransition)
                }

                if navigation.isKeyboardShortcutsPresented {
                    KeyboardShortcutsModal(onDismiss: dismissKeyboardShortcuts)
                        .offset(y: height > 620 ? -18 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                        .transition(
                            .asymmetric(
                                insertion: .opacity
                                    .combined(with: .scale(scale: 0.96, anchor: .center))
                                    .combined(with: .offset(y: -6)),
                                removal: .opacity
                                    .combined(with: .scale(scale: 0.97, anchor: .center))
                            )
                        )
                }
            }
            .frame(width: proxy.size.width, height: height, alignment: .top)
        }
        .onKeyPress(.escape) {
            guard navigation.isAnyModalPresented else { return .ignored }
            dismissActiveModal()
            return .handled
        }
    }

    private var quickAddReminderInitialDraft: QuickAddReminderDraft {
        if let initialDate = navigation.quickAddReminderInitialDate {
            return QuickAddReminderDraft.forDate(
                initialDate,
                taskId: navigation.quickAddReminderInitialTaskId
            )
        }
        return QuickAddReminderDraft(taskId: navigation.quickAddReminderInitialTaskId)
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

    private func dismissQuickAddReminder() {
        withAnimation(TaskifyTheme.Animation.modal) {
            navigation.dismissQuickAddReminder()
        }
    }

    private func toggleKeyboardShortcuts() {
        withAnimation(TaskifyTheme.Animation.modal) {
            navigation.toggleKeyboardShortcuts()
        }
    }

    private func dismissKeyboardShortcuts() {
        withAnimation(TaskifyTheme.Animation.modal) {
            navigation.dismissKeyboardShortcuts()
        }
    }

    private func dismissActiveModal() {
        withAnimation(TaskifyTheme.Animation.modal) {
            _ = navigation.dismissActiveModal()
        }
    }
}

extension ContentView where DetailContent == DefaultSectionDetailView {
    init(navigation: AppNavigationState, badgeStore: SidebarBadgeStore) {
        self.init(navigation: navigation, badgeStore: badgeStore) { section in
            DefaultSectionDetailView(
                section: section,
                navigation: navigation,
                onRequestNewReminder: { initialDate, taskId in
                    withAnimation(TaskifyTheme.Animation.modal) {
                        navigation.presentQuickAddReminder(
                            initialDate: initialDate,
                            taskId: taskId
                        )
                    }
                }
            )
        }
    }
}

struct DefaultSectionDetailView: View {
    let section: AppSection
    var navigation: AppNavigationState? = nil
    var onRequestNewReminder: ((Date?, UUID?) -> Void)? = nil

    var body: some View {
        ZStack {
            switch section {
            case .today:
                TodaySectionView(onRequestNewReminder: { date in
                    onRequestNewReminder?(date, nil)
                })
                .transition(.opacity)
            case .calendar:
                CalendarSectionView(
                    navigation: navigation,
                    onRequestNewReminder: { date in
                        onRequestNewReminder?(date, nil)
                    }
                )
                .transition(.opacity)
            case .tasks:
                TasksSectionView()
                    .transition(.opacity)
            case .notes:
                NotesSectionView(navigation: navigation)
                    .transition(.opacity)
            }
        }
        .animation(TaskifyTheme.Animation.quick, value: section)
    }
}
