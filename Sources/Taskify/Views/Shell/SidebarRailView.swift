import SwiftUI

struct SidebarRailView: View {
    let selectedSection: AppSection
    let badgeCount: (AppSection) -> Int?
    let onSelectSection: (AppSection) -> Void
    let onToggleSidebar: () -> Void
    let onNewTask: () -> Void
    var onShowKeyboardShortcuts: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.taskifyWindowActiveOverride) private var windowActiveOverride
    @ViewState private var isNewTaskHovered = false
    @ViewState private var isShortcutsHovered = false

    private var isWindowActive: Bool {
        windowActiveOverride ?? appearsActive
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
                .padding(.top, TaskifyTheme.Layout.sidebarTrafficLightClearance)
                .padding(.leading, 18)
                .padding(.trailing, 10)

            VStack(spacing: 3) {
                ForEach(AppSection.allCases) { section in
                    SidebarNavRowView(
                        section: section,
                        badgeCount: badgeCount(section),
                        isSelected: selectedSection == section,
                        onSelect: { onSelectSection(section) }
                    )
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)

            Spacer(minLength: TaskifyTheme.Spacing.md)

            newTaskFooter
                .padding(.horizontal, 10)
                .padding(.bottom, TaskifyTheme.Layout.workspaceCanvasInset)
        }
        .frame(width: TaskifyTheme.Layout.sidebarRailWidth)
        .frame(maxHeight: .infinity)
    }

    private var headerRow: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs) {
            Text("Taskify")
                .font(.system(size: 13, weight: .semibold, design: .default))
                .tracking(TaskifyTheme.Tracking.snug)
                .foregroundStyle(
                    isWindowActive
                        ? TaskifyTheme.Colors.textSecondary
                        : TaskifyTheme.Colors.textTertiary
                )

            Spacer(minLength: TaskifyTheme.Spacing.xs)

            HStack(spacing: 2) {
                if let onShowKeyboardShortcuts {
                    keyboardShortcutsButton(action: onShowKeyboardShortcuts)
                }

                SidebarToggleButton(isSidebarVisible: true, action: onToggleSidebar)
            }
        }
        .frame(height: 26)
    }

    private func keyboardShortcutsButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "keyboard")
                .font(.system(size: 12.5, weight: .regular))
                .foregroundStyle(
                    isShortcutsHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : (isWindowActive
                            ? TaskifyTheme.Colors.textSecondary
                            : TaskifyTheme.Colors.textTertiary)
                )
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isShortcutsHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isShortcutsHovered = hovering
            }
        }
        .help(ShellChromeCopy.keyboardShortcutsHelp)
        .accessibilityLabel(ShellChromeCopy.keyboardShortcutsTitle)
        .accessibilityHint("Shortcut ⌘/")
    }

    private var newTaskFooter: some View {
        let shape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)

        return Button(action: onNewTask) {
            HStack(spacing: TaskifyTheme.Spacing.xs) {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isWindowActive
                            ? TaskifyTheme.Colors.accent
                            : TaskifyTheme.Colors.textTertiary
                    )
                    .frame(width: 20, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(newTaskIconFill)
                    )
                    .accessibilityHidden(true)

                Text("New Task")
                    .font(TaskifyTheme.Typography.callout.weight(.medium))
                    .foregroundStyle(
                        isWindowActive
                            ? TaskifyTheme.Colors.textPrimary
                            : TaskifyTheme.Colors.textSecondary
                    )
                    .lineLimit(1)

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                KeycapView("⌘N")
                    .opacity(isWindowActive ? 1.0 : 0.72)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                shape
                    .fill(newTaskPillFill)
            )
            .overlay(
                shape
                    .strokeBorder(newTaskPillBorder, lineWidth: 1)
            )
            .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.medium)
            .shadow(
                color: isNewTaskHovered && isWindowActive
                    ? TaskifyTheme.Elevation.subtle.color(for: colorScheme)
                    : .clear,
                radius: TaskifyTheme.Elevation.subtle.radius,
                y: TaskifyTheme.Elevation.subtle.y
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isNewTaskHovered = hovering
            }
        }
        .help("New Task (⌘N)")
        .accessibilityLabel("New Task")
        .accessibilityHint("Shortcut ⌘N")
    }

    private var newTaskIconFill: Color {
        guard isWindowActive else { return TaskifyTheme.Colors.subtleFill }
        return isNewTaskHovered
            ? TaskifyTheme.Colors.accentHoverFill
            : TaskifyTheme.Colors.accentFill
    }

    private var newTaskPillFill: Color {
        if !isWindowActive {
            return colorScheme == .dark
                ? TaskifyTheme.Colors.canvas.opacity(0.55)
                : TaskifyTheme.Colors.subtleFill
        }
        if isNewTaskHovered {
            return TaskifyTheme.Colors.elevatedSurface
        }
        return colorScheme == .dark
            ? TaskifyTheme.Colors.canvas
            : TaskifyTheme.Colors.canvas.opacity(0.68)
    }

    private var newTaskPillBorder: Color {
        if !isWindowActive {
            return TaskifyTheme.Colors.hairline.opacity(colorScheme == .dark ? 0.45 : 0.65)
        }
        return isNewTaskHovered
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }
}
