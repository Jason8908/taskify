import SwiftUI

struct SidebarToggleButton: View {
    let isSidebarVisible: Bool
    let action: () -> Void

    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.taskifyWindowActiveOverride) private var windowActiveOverride
    @ViewState private var isHovered = false

    private var isWindowActive: Bool {
        windowActiveOverride ?? appearsActive
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: "sidebar.leading")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(foregroundColor)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .help(ShellChromeCopy.sidebarToggleHelp(isSidebarVisible: isSidebarVisible))
        .accessibilityLabel(ShellChromeCopy.sidebarToggleTitle(isSidebarVisible: isSidebarVisible))
        .accessibilityHint("Shortcut ⌃⌘S")
    }

    private var foregroundColor: Color {
        if isHovered {
            return TaskifyTheme.Colors.textPrimary
        }
        return isWindowActive
            ? TaskifyTheme.Colors.textSecondary
            : TaskifyTheme.Colors.textTertiary
    }
}

struct WorkspaceCanvasContainer<Content: View>: View {
    let isSidebarVisible: Bool
    let onExpandSidebar: () -> Void
    private let content: Content

    @Environment(\.colorScheme) private var colorScheme

    init(
        isSidebarVisible: Bool,
        onExpandSidebar: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.isSidebarVisible = isSidebarVisible
        self.onExpandSidebar = onExpandSidebar
        self.content = content()
    }

    private var canvasShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.large, style: .continuous)
    }

    var body: some View {
        VStack(spacing: 0) {
            if !isSidebarVisible {
                collapsedTopChrome
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TaskifyTheme.Colors.canvas)
                .clipShape(canvasShape)
                .overlay(
                    canvasShape
                        .strokeBorder(TaskifyTheme.Colors.hairline, lineWidth: 1)
                        .allowsHitTesting(false)
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.large)
                .shadow(
                    color: colorScheme == .dark ? .clear : Color.black.opacity(0.03),
                    radius: 2,
                    y: 0.5
                )
                .padding(.top, isSidebarVisible ? TaskifyTheme.Layout.workspaceCanvasInset : 0)
                .padding(.leading, isSidebarVisible ? 0 : TaskifyTheme.Layout.workspaceCanvasInset)
                .padding(.trailing, TaskifyTheme.Layout.workspaceCanvasInset)
                .padding(.bottom, TaskifyTheme.Layout.workspaceCanvasInset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var collapsedTopChrome: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            SidebarToggleButton(isSidebarVisible: false, action: onExpandSidebar)
            Spacer(minLength: 0)
        }
        .padding(.leading, TaskifyTheme.Layout.collapsedExpandButtonLeading)
        .padding(.trailing, TaskifyTheme.Layout.workspaceCanvasInset)
        .frame(height: TaskifyTheme.Layout.collapsedChromeHeight)
    }
}
