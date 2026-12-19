import SwiftUI

private struct TaskifyWindowActiveOverrideKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

extension EnvironmentValues {
    var taskifyWindowActiveOverride: Bool? {
        get { self[TaskifyWindowActiveOverrideKey.self] }
        set { self[TaskifyWindowActiveOverrideKey.self] = newValue }
    }
}

enum ShellChromeCopy {
    static func sidebarToggleTitle(isSidebarVisible: Bool) -> String {
        isSidebarVisible ? "Hide Sidebar" : "Show Sidebar"
    }

    static func sidebarToggleHelp(isSidebarVisible: Bool) -> String {
        "\(sidebarToggleTitle(isSidebarVisible: isSidebarVisible)) (⌃⌘S)"
    }

    static let keyboardShortcutsTitle = "Keyboard Shortcuts"
    static let keyboardShortcutsHelp = "Keyboard Shortcuts (⌘/)"

    static func sectionIconColor(for section: AppSection) -> Color {
        section == .today ? TaskifyTheme.Colors.todayText : section.accentColor
    }
}

struct SidebarNavRowView: View {
    let section: AppSection
    let badgeCount: Int?
    let isSelected: Bool
    let onSelect: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.taskifyWindowActiveOverride) private var windowActiveOverride
    @ViewState private var isHovered = false

    private var isWindowActive: Bool {
        windowActiveOverride ?? appearsActive
    }

    private var rowShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
    }

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: TaskifyTheme.Spacing.xs + 1) {
                iconBadge

                Text(section.title)
                    .font(TaskifyTheme.Typography.body.weight(isSelected ? .medium : .regular))
                    .foregroundStyle(titleColor)
                    .lineLimit(1)

                Spacer(minLength: TaskifyTheme.Spacing.xs)

                if let badgeCount {
                    Text("\(badgeCount)")
                        .font(TaskifyTheme.Typography.sidebarBadge)
                        .foregroundStyle(badgeColor)
                        .padding(.trailing, 2)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(rowBackground)
            .contentShape(rowShape)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityLabel(section.title)
        .accessibilityValue(badgeCount.map { "\($0) items" } ?? "")
        .accessibilityHint("Shortcut \(section.shortcutLabel)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var iconBadge: some View {
        Image(systemName: section.systemImage)
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(ShellChromeCopy.sectionIconColor(for: section).opacity(iconForegroundOpacity))
            .frame(width: 22, height: 22)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(section.accentFill.opacity(iconFillOpacity))
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isSelected {
            if isWindowActive {
                rowShape
                    .fill(activePillFill)
                    .overlay(
                        rowShape
                            .strokeBorder(activePillBorder, lineWidth: 1)
                    )
                    .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.medium)
                    .shadow(
                        color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                        radius: TaskifyTheme.Elevation.subtle.radius,
                        y: TaskifyTheme.Elevation.subtle.y
                    )
            } else {
                rowShape
                    .fill(inactivePillFill)
                    .overlay(
                        rowShape
                            .strokeBorder(inactivePillBorder, lineWidth: 1)
                    )
            }
        } else if isHovered {
            rowShape
                .fill(TaskifyTheme.Colors.hoverFill)
        }
    }

    private var activePillFill: Color {
        colorScheme == .dark
            ? TaskifyTheme.Colors.elevatedSurface
            : TaskifyTheme.Colors.canvas
    }

    private var activePillBorder: Color {
        colorScheme == .dark
            ? TaskifyTheme.Colors.subtleBorder
            : TaskifyTheme.Colors.hairline
    }

    private var inactivePillFill: Color {
        colorScheme == .dark
            ? TaskifyTheme.Colors.canvas.opacity(0.65)
            : TaskifyTheme.Colors.subtleFill
    }

    private var inactivePillBorder: Color {
        colorScheme == .dark
            ? TaskifyTheme.Colors.hairline.opacity(0.45)
            : TaskifyTheme.Colors.hairline.opacity(0.65)
    }

    private var titleColor: Color {
        if isSelected {
            return isWindowActive
                ? TaskifyTheme.Colors.textPrimary
                : TaskifyTheme.Colors.textSecondary
        }
        if isHovered {
            return TaskifyTheme.Colors.textPrimary
        }
        return isWindowActive
            ? TaskifyTheme.Colors.textPrimary.opacity(0.82)
            : TaskifyTheme.Colors.textSecondary.opacity(0.82)
    }

    private var badgeColor: Color {
        if isSelected && isWindowActive {
            return TaskifyTheme.Colors.textSecondary
        }
        return TaskifyTheme.Colors.textTertiary
    }

    private var iconForegroundOpacity: Double {
        if !isWindowActive {
            return isSelected ? 0.72 : 0.62
        }
        return isSelected || isHovered ? 1.0 : 0.90
    }

    private var iconFillOpacity: Double {
        if !isWindowActive {
            return isSelected ? 0.68 : 0.52
        }
        return isSelected ? 1.0 : (isHovered ? 0.95 : 0.78)
    }
}
